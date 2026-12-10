// One held configuration bank crosses with a commit/ack handshake.  Settings
// are live: tagged audio and read_32 snapshots may remain open while a new
// atomic bank is applied. Software discards transitional snapshot frames.
module receiver_control_16ch_bd(
 input wire clk128,locked,stream_open,audio_open,config_toggle,
 input wire [1791:0] receiver_banks,
 input wire [3:0] capture_channel,
 input wire signed [13:0] simulated_sample,external_sample,
 input wire simulated_valid,external_valid,
 input wire [15:0] pre_clip,
 input wire post_clip,audio_clip,
 input wire [3:0] post_clip_channel,audio_clip_channel,
 input wire clip_count_req,
 input wire [1:0] clip_count_select,
 output reg config_ack=0,clip_count_ack=0,
 output reg [47:0] clip_count_snapshot=0,
 output wire [2:0] clip_flags,
 output wire simulator_run,active_external,capture_open,iq_mode,audio_enable,pair_mode,
 output wire [47:0] simulator_phase,
 output wire [767:0] tune_phases,
 output wire [63:0] pre_gains,post_gains,audio_gains,
 output wire [15:0] lsb_modes,
 output reg [3:0] selected_channel=0,
 output wire signed [13:0] selected_sample,
 output wire selected_valid
);
 reg [111:0] config_active[0:15];
 // One local CE per receiver bank prevents a single high-fanout enable from
 // spanning all 896 configuration registers at 128 MHz.
 (* max_fanout=32 *) reg [15:0] config_load=0;
 initial begin
  config_active[0]=112'h000871353f7ced901d70a3d70a3e;
  config_active[1]=112'h000871353f7ced90392b020c49be;
  config_active[2]=112'h000871353f7ced90712f1a9fbe7a;
  config_active[3]=112'h000871353f7ced90a22d0e56041a;
  config_active[4]=112'h000871353f7ced90e12f1a9fbe7a;
  config_active[5]=112'h000871353f7ced9121999999999a;
  config_active[6]=112'h000871353f7ced91512f1a9fbe7a;
  config_active[7]=112'h000871353f7ced91c12f1a9fbe7a;
  config_active[8]=112'h000871353f7ced901d70a3d70a3e;
  config_active[9]=112'h000871353f7ced90392b020c49be;
  config_active[10]=112'h000871353f7ced90712f1a9fbe7a;
  config_active[11]=112'h000871353f7ced90a22d0e56041a;
  config_active[12]=112'h000871353f7ced90e12f1a9fbe7a;
  config_active[13]=112'h000871353f7ced9121999999999a;
  config_active[14]=112'h000871353f7ced91512f1a9fbe7a;
  config_active[15]=112'h000871353f7ced91c12f1a9fbe7a;
 end
 (* ASYNC_REG="TRUE" *) reg op1=0,op2=0,aop1=0,aop2=0,cfg_meta=0,cfg_sync=0;
 (* ASYNC_REG="TRUE" *) reg count_req_meta=0,count_req_sync=0;
 reg [2:0] flags[0:15];
 reg [47:0] counts[0:47];
 integer c;
 initial begin
  for(c=0;c<16;c=c+1)flags[c]=0;
  for(c=0;c<48;c=c+1)counts[c]=0;
 end
 always @(posedge clk128)begin
  op1<=stream_open;op2<=op1;aop1<=audio_open;aop2<=aop1;
  cfg_meta<=config_toggle;cfg_sync<=cfg_meta;
  count_req_meta<=clip_count_req;count_req_sync<=count_req_meta;
  selected_channel<=capture_channel;
  if(count_req_sync!=clip_count_ack)begin
   clip_count_snapshot<=clip_count_select<3 ? counts[capture_channel*3+clip_count_select] : 0;
   clip_count_ack<=count_req_sync;
  end
  if(cfg_sync!=config_ack)begin
   config_load<=16'hffff;config_ack<=cfg_sync;
   for(c=0;c<16;c=c+1)flags[c]<=0;
   for(c=0;c<48;c=c+1)counts[c]<=0;
  end else begin
   config_load<=0;
   for(c=0;c<16;c=c+1)begin
    flags[c]<=flags[c] | {audio_clip && audio_clip_channel==c,post_clip && post_clip_channel==c,pre_clip[c]};
    if(pre_clip[c] && !(&counts[c*3]))counts[c*3]<=counts[c*3]+1'b1;
    if(post_clip && post_clip_channel==c && !(&counts[c*3+1]))counts[c*3+1]<=counts[c*3+1]+1'b1;
    if(audio_clip && audio_clip_channel==c && !(&counts[c*3+2]))counts[c*3+2]<=counts[c*3+2]+1'b1;
   end
  end
  for(c=0;c<16;c=c+1)
   if(config_load[c]) config_active[c]<=receiver_banks[c*112 +: 112];
 end
 for(genvar ch=0;ch<16;ch=ch+1)begin:controls
  assign tune_phases[ch*48 +: 48]=config_active[ch][2 +: 48];
  assign pre_gains[ch*4 +: 4]=config_active[ch][100 +: 4];
  assign post_gains[ch*4 +: 4]=config_active[ch][104 +: 4];
  assign audio_gains[ch*4 +: 4]=config_active[ch][108 +: 4];
  assign lsb_modes[ch]=config_active[ch][98];
 end
 wire [111:0] selected_config=config_active[selected_channel];
 assign clip_flags=flags[capture_channel];
 assign capture_open=op2;
 assign active_external=config_active[0][0];
 assign simulator_phase=config_active[0][50 +: 48];
 assign simulator_run=locked;
 assign iq_mode=selected_config[1];
 assign audio_enable=selected_config[99];
 assign pair_mode=selected_config[99:98]==1;
 assign selected_sample=active_external?external_sample:simulated_sample;
 assign selected_valid=locked && (active_external?external_valid:simulated_valid);
endmodule
