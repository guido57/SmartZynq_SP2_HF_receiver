// `read_32` capture source selector.  Software keeps capture_wideband stable
// for one finite capture; changing it selects the source for the next open.
module capture_snapshot_16ch_bd(
 input wire clk128,bus_clk,locked,stream_open,rden,capture_open,capture_wideband,
 input wire signed [13:0] sample_in,input wire sample_valid,
 input wire [767:0] tune_phases,input wire [3:0] selected_channel,
 input wire [3:0] pan_gain_shift,
 output wire [31:0] data,output wire empty,eof
);
 wire [31:0] pan_data,wide_data;
 wire pan_empty,pan_eof,wide_empty,wide_eof;
 // capture_wideband is a bus-clock control.  It is stable before opening
 // read_32, but synchronize it before it gates either 128 MHz capture path.
 (* ASYNC_REG="TRUE" *) reg mode_meta=0,mode_sync=0;
 (* ASYNC_REG="TRUE" *) reg capture_meta=0,capture_sync=0;
 always @(posedge clk128) begin
  mode_meta<=capture_wideband;
  mode_sync<=mode_meta;
  capture_meta<=capture_open;
  capture_sync<=capture_meta;
 end
 panadapter_16ch_bd pan(
  .clk128(clk128),.bus_clk(bus_clk),.locked(locked),
  // The panadapter snapshot's capture_open input is also used by its
  // bus-clock empty/read logic, so give it the original bus-domain signal.
  // The module synchronizes it internally before controlling 128 MHz writes.
  .capture_open(stream_open),.capture_enable(!mode_sync),.rden(rden),
  .sample_in(sample_in),.sample_valid(sample_valid),.tune_phases(tune_phases),
  .selected_channel(selected_channel),.pan_gain_shift(pan_gain_shift),
  .data(pan_data),.empty(pan_empty),.eof(pan_eof));
 ssb_snapshot_bd #(.AW(12)) wide(
  .clk128(clk128),.bus_clk(bus_clk),.locked(locked),.stream_open(stream_open),
  .capture_open(capture_sync && mode_sync),.iq_mode(1'b0),.rden(rden),
  .selected_sample(sample_in),.selected_valid(sample_valid),.ddc_i(24'sd0),.ddc_q(24'sd0),
  .ddc_valid(1'b0),.audio_enable(1'b0),.audio_valid(1'b0),.pair_mode(1'b0),
  .audio_out(16'sd0),.data(wide_data),.empty(wide_empty),.eof(wide_eof));
 // These outputs are sampled in bus_clk. capture_wideband originates in that
 // domain and is held throughout a finite read, so do not send mode_sync back
 // across the clock boundary.
 assign data=capture_wideband ? wide_data : pan_data;
 assign empty=capture_wideband ? wide_empty : pan_empty;
 assign eof=capture_wideband ? wide_eof : pan_eof;
endmodule
