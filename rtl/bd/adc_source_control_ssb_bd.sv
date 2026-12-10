// Atomic configuration and ADC source selection, in the 128 MHz domain.
module adc_source_control_ssb_bd(
 input wire clk128,locked,stream_open,config_toggle,
 input wire [111:0] receiver_config,
 input wire signed [13:0] simulated_sample,external_sample,
 input wire simulated_valid,external_valid,
 output wire simulator_run,active_external,capture_open,iq_mode,audio_enable,lsb_mode,
 output reg pair_mode=0,
 output wire [47:0] simulator_phase,tune_phase,
 output wire [3:0] pre_gain_shift,post_gain_shift,audio_gain_shift,
 input wire pre_clip,post_clip,audio_clip,
 input wire clip_count_req,
 input wire [1:0] clip_count_select,
 output reg clip_count_ack=0,
 output reg [47:0] clip_count_snapshot=0,
 output reg [2:0] clip_flags=0,
 output wire signed [13:0] selected_sample,
 output wire selected_valid
);
 (* ASYNC_REG="TRUE" *) reg op1=0,op2=0;
 (* ASYNC_REG="TRUE" *) reg cfg_meta=0,cfg_sync=0;
 (* ASYNC_REG="TRUE" *) reg count_req_meta=0,count_req_sync=0;
 reg [47:0] pre_count=0,post_count=0,audio_count=0;
 reg cfg_seen=0;
 reg [111:0] config_active={12'b0,2'b00,48'd4398046511104,48'd4398046511104,2'b00};
 always @(posedge clk128)pair_mode<=config_active[99:98]==2'b01;
 always @(posedge clk128) begin
  op1<=stream_open;op2<=op1;cfg_meta<=config_toggle;cfg_sync<=cfg_meta;
  count_req_meta<=clip_count_req;count_req_sync<=count_req_meta;
  if(count_req_sync!=clip_count_ack) begin
   case(clip_count_select)
    0:clip_count_snapshot<=pre_count;
    1:clip_count_snapshot<=post_count;
    2:clip_count_snapshot<=audio_count;
    default:clip_count_snapshot<=0;
   endcase
   clip_count_ack<=count_req_sync;
  end
  // Bus-side bank remains stable after commit. Apply between complete frames.
  if(!op2 && cfg_sync!=cfg_seen) begin
   config_active<=receiver_config;cfg_seen<=cfg_sync;clip_flags<=0;
   pre_count<=0;post_count<=0;audio_count<=0;
  end
  else begin
   clip_flags<=clip_flags | {audio_clip,post_clip,pre_clip};
   if(pre_clip && !(&pre_count)) pre_count<=pre_count+1'b1;
   if(post_clip && !(&post_count)) post_count<=post_count+1'b1;
   if(audio_clip && !(&audio_count)) audio_count<=audio_count+1'b1;
  end
 end
 assign active_external=config_active[0];
 assign iq_mode=config_active[1];
 assign audio_enable=config_active[99];
 assign lsb_mode=config_active[98];
 assign capture_open=op2;
 assign tune_phase=config_active[49:2];
 assign simulator_phase=config_active[97:50];
 assign pre_gain_shift=config_active[103:100];
 assign post_gain_shift=config_active[107:104];
 assign audio_gain_shift=config_active[111:108];
 assign simulator_run=locked;
 assign selected_sample=active_external?external_sample:simulated_sample;
 assign selected_valid=locked && (active_external?external_valid:simulated_valid);
endmodule
