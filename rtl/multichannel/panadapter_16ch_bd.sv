// Shared wideband panadapter for the multichannel receiver.
//
// This path is independent of the eight 8 ksample/s receiver DDCs.  Connect
// tune_phases and selected_channel to the existing receiver-control outputs;
// the panadapter then follows the selected receiver automatically.  Use
// capture_open/rden/data/empty/eof with the finite read_32 endpoint.  The
// capture contains 2^AW complex samples as interleaved signed 32-bit words:
// I0, Q0, I1, Q1, ... .  With the default AW=12 and 256 ksample/s output this
// is 16 ms of I/Q, suitable for a 256 kHz FFT display (62.5 Hz FFT bins).
module panadapter_16ch_bd #(
 parameter AW=12,
 parameter SETTLE=256
)(
 input wire clk128,
 input wire bus_clk,
 input wire locked,
 input wire capture_open,
 input wire capture_enable,
 input wire rden,
 input wire signed [13:0] sample_in,
 input wire sample_valid,
 input wire [767:0] tune_phases,
 input wire [3:0] selected_channel,
 input wire [3:0] pan_gain_shift,
 output wire [31:0] data,
 output wire empty,
 output wire eof
);
 wire signed [31:0] ddc_i,ddc_q;
 wire ddc_valid;
 // The selected receiver's tuning word and the bus-owned pan gain are
 // registered locally.  This isolates the 128 MHz NCO/capture path from the
 // wide configuration bank and from the 100 MHz register bus.
 reg [47:0] tune_phase=0;
 (* ASYNC_REG="TRUE" *) reg [3:0] gain_meta=0,gain_sync=0;
 always @(posedge clk128) begin
  tune_phase<=tune_phases[selected_channel*48 +: 48];
  gain_meta<=pan_gain_shift;
  gain_sync<=gain_meta;
 end

 panadapter_256k_ddc_bd ddc(
  .clk128(clk128),.sample_in(sample_in),.sample_valid(sample_valid),
  .phase_increment_in(tune_phase),.i_out(ddc_i),.q_out(ddc_q),
  .output_valid(ddc_valid)
 );

 panadapter_snapshot_bd #(.AW(AW),.SETTLE(SETTLE)) snapshot(
  .clk128(clk128),.bus_clk(bus_clk),.locked(locked),
  .capture_open(capture_open),.capture_enable(capture_enable),.rden(rden),.ddc_i(ddc_i),.ddc_q(ddc_q),.gain_shift(gain_sync),
  .ddc_valid(ddc_valid),.data(data),.empty(empty),.eof(eof)
 );
endmodule

// 64 MS/s real input to 256 ksample/s complex output.  The three CIC stages
// decimate by 10, 5 and 5, for a total factor of 250.  Their normalisation
// shifts approximate the individual CIC gains (1000, 125 and 125), avoiding
// accumulator growth while retaining the ADC's useful dynamic range.
module panadapter_256k_ddc_bd(
 input wire clk128,
 input wire signed [13:0] sample_in,
 input wire sample_valid,
 input wire [47:0] phase_increment_in,
 output wire signed [31:0] i_out,
 output wire signed [31:0] q_out,
 output wire output_valid
);
 localparam MIX_W=30;
 reg signed [15:0] sine_lut [0:255];
 reg [47:0] nco_phase=0;
 wire signed [15:0] nco_sine=sine_lut[nco_phase[47:40]];
 wire signed [15:0] nco_cosine=sine_lut[nco_phase[47:40]+8'd64];
 wire signed [MIX_W-1:0] mixer_product_i=sample_in*nco_cosine;
 wire signed [MIX_W-1:0] mixer_product_q=sample_in*nco_sine;
 reg signed [MIX_W-1:0] mixed_i=0,mixed_q=0;
 reg mixed_valid=0;

 initial $readmemh("sine_lut.mem",sine_lut);
 always @(posedge clk128) begin
  if(sample_valid) nco_phase<=nco_phase+phase_increment_in;
  mixed_valid<=sample_valid;
  if(sample_valid) begin
   mixed_i<=mixer_product_i;
   mixed_q<=-mixer_product_q;
  end
 end

 wire signed [MIX_W-1:0] cic1_i,cic1_q,cic2_i,cic2_q,cic3_i,cic3_q;
 wire cic1_valid,cic2_valid,cic3_valid;
 panadapter_cic_decimator_n3 #(.WIDTH(MIX_W),.DECIMATION(10),.SCALE_SHIFT(10)) stage1(
  .clk(clk128),.in_i(mixed_i),.in_q(mixed_q),.in_valid(mixed_valid),
  .out_i(cic1_i),.out_q(cic1_q),.out_valid(cic1_valid));
 panadapter_cic_decimator_n3 #(.WIDTH(MIX_W),.DECIMATION(5),.SCALE_SHIFT(7)) stage2(
  .clk(clk128),.in_i(cic1_i),.in_q(cic1_q),.in_valid(cic1_valid),
  .out_i(cic2_i),.out_q(cic2_q),.out_valid(cic2_valid));
 panadapter_cic_decimator_n3 #(.WIDTH(MIX_W),.DECIMATION(5),.SCALE_SHIFT(7)) stage3(
  .clk(clk128),.in_i(cic2_i),.in_q(cic2_q),.in_valid(cic2_valid),
  .out_i(cic3_i),.out_q(cic3_q),.out_valid(cic3_valid));

 // Remove the Q1.15 NCO table scale after the CIC chain.
 assign i_out=cic3_i >>> 15;
 assign q_out=cic3_q >>> 15;
 assign output_valid=cic3_valid;
endmodule

// Three-stage CIC with one output per DECIMATION valid input words.
module panadapter_cic_decimator_n3 #(
 parameter WIDTH=30,
 parameter DECIMATION=5,
 parameter SCALE_SHIFT=7
)(
 input wire clk,
 input wire signed [WIDTH-1:0] in_i,in_q,
 input wire in_valid,
 output reg signed [WIDTH-1:0] out_i=0,out_q=0,
 output reg out_valid=0
);
 localparam ACC_W=WIDTH+10;
 reg signed [ACC_W-1:0] integ_i[0:2],integ_q[0:2];
 reg signed [ACC_W-1:0] delay_i[0:2],delay_q[0:2];
 wire signed [ACC_W-1:0] comb0_i=integ_i[2]-delay_i[0];
 wire signed [ACC_W-1:0] comb0_q=integ_q[2]-delay_q[0];
 wire signed [ACC_W-1:0] comb1_i=comb_stage0_i-delay_i[1];
 wire signed [ACC_W-1:0] comb1_q=comb_stage0_q-delay_q[1];
 wire signed [ACC_W-1:0] comb2_i=comb_stage1_i-delay_i[2];
 wire signed [ACC_W-1:0] comb2_q=comb_stage1_q-delay_q[2];
 reg signed [ACC_W-1:0] comb_stage0_i=0,comb_stage0_q=0;
 reg signed [ACC_W-1:0] comb_stage1_i=0,comb_stage1_q=0;
 reg comb_valid0=0,comb_valid1=0;
 reg [15:0] count=0;
 integer n;

 initial begin
  for(n=0;n<3;n=n+1) begin
   integ_i[n]=0; integ_q[n]=0; delay_i[n]=0; delay_q[n]=0;
  end
 end
 always @(posedge clk) begin
  comb_valid0<=0;
  comb_valid1<=comb_valid0;
  out_valid<=comb_valid1;
  if(in_valid) begin
   integ_i[0]<=integ_i[0]+{{10{in_i[WIDTH-1]}},in_i};
   integ_q[0]<=integ_q[0]+{{10{in_q[WIDTH-1]}},in_q};
   integ_i[1]<=integ_i[1]+integ_i[0];
   integ_q[1]<=integ_q[1]+integ_q[0];
   integ_i[2]<=integ_i[2]+integ_i[1];
   integ_q[2]<=integ_q[2]+integ_q[1];
   if(count==DECIMATION-1) begin
    count<=0;
    delay_i[0]<=integ_i[2]; delay_q[0]<=integ_q[2];
    comb_stage0_i<=comb0_i; comb_stage0_q<=comb0_q;
    comb_valid0<=1;
   end else count<=count+1'b1;
  end
  if(comb_valid0) begin
   comb_stage1_i<=comb1_i; comb_stage1_q<=comb1_q;
   delay_i[1]<=comb_stage0_i; delay_q[1]<=comb_stage0_q;
  end
  if(comb_valid1) begin
   out_i<=comb2_i >>> SCALE_SHIFT;
   out_q<=comb2_q >>> SCALE_SHIFT;
   delay_i[2]<=comb_stage1_i; delay_q[2]<=comb_stage1_q;
  end
 end
endmodule

// Capture exactly 2^AW complex panadapter samples.  The read side uses the
// established finite-endpoint contract: empty remains asserted until a whole
// capture is ready, then eof asserts after the final Q word is accepted.
module panadapter_snapshot_bd #(
 parameter AW=12,
 parameter SETTLE=256
)(
 input wire clk128,bus_clk,locked,capture_open,capture_enable,rden,
 input wire signed [31:0] ddc_i,ddc_q,
 input wire ddc_valid,
 input wire [3:0] gain_shift,
 output wire [31:0] data,
 output wire empty,eof
);
 localparam N=1<<AW;
 reg [31:0] memory_i[0:N-1];
 reg [31:0] memory_q[0:N-1];
 reg [AW-1:0] wrptr=0;
 reg [15:0] settle=0;
 reg done_capture=0;
 // capture_open originates in the 100 MHz Xillybus clock domain.  Only its
 // synchronized copy may control the 128 MHz capture RAM write enables.
 (* ASYNC_REG="TRUE" *) reg capture_meta=0,capture_sync=0;
 always @(posedge clk128) begin
  capture_meta<=capture_open;
  capture_sync<=capture_meta;
  if(!capture_sync || !capture_enable || !locked) begin
   wrptr<=0; settle<=0; done_capture<=0;
  end else if(!done_capture && ddc_valid) begin
   if(settle<SETTLE) settle<=settle+1'b1;
   else begin
    memory_i[wrptr]<=gain_i;
    memory_q[wrptr]<=gain_q;
    if(wrptr==N-1) done_capture<=1;
    else wrptr<=wrptr+1'b1;
   end
  end
 end

 wire signed [35:0] scaled_i=$signed(ddc_i) <<< gain_shift;
 wire signed [35:0] scaled_q=$signed(ddc_q) <<< gain_shift;
 wire signed [31:0] gain_i=scaled_i>36'sd2147483647 ? 32'sh7fffffff :
                           scaled_i< -36'sd2147483648 ? -32'sd2147483648 : scaled_i[31:0];
 wire signed [31:0] gain_q=scaled_q>36'sd2147483647 ? 32'sh7fffffff :
                           scaled_q< -36'sd2147483648 ? -32'sd2147483648 : scaled_q[31:0];

 (* ASYNC_REG="TRUE" *) reg ready1=0,ready2=0;
 reg armed=0;
 reg [AW+1:0] rdptr=0;
 reg [31:0] read_i=0,read_q=0;
 reg select_q=0;
 wire [AW+1:0] words=N*2;
 wire [AW-1:0] read_address=rdptr[AW:1];
 assign data=select_q?read_q:read_i;
 assign empty=!capture_open || !armed || !ready2 || rdptr==words;
 assign eof=armed && ready2 && rdptr==words;
 always @(posedge bus_clk) begin
  ready1<=done_capture;
  ready2<=ready1;
  if(!capture_open) begin
   rdptr<=0;
   armed<=0;
  end else begin
   if(!ready2) armed<=1;
   if(rden && !empty) begin
    read_i<=memory_i[read_address];
    read_q<=memory_q[read_address];
    select_q<=rdptr[0];
    rdptr<=rdptr+1'b1;
   end
  end
 end
endmodule
