`timescale 1ns/1ps
module tb_ssb_8ch_control;
 reg clk128=0;always #3.90625 clk128=~clk128;
 reg locked=1,stream_open=0,audio_open=0,config_toggle=0;
 reg [895:0] receiver_banks=0;
 reg [2:0] capture_channel=0;
 reg signed [13:0] simulated_sample=14'sd123,external_sample=-14'sd456;
 reg simulated_valid=1,external_valid=1;
 reg [7:0] pre_clip=0;
 reg post_clip=0,audio_clip=0;
 reg [2:0] post_clip_channel=0,audio_clip_channel=0;
 reg clip_count_req=0;
 reg [1:0] clip_count_select=0;
 wire config_ack,clip_count_ack,simulator_run,active_external,capture_open,iq_mode,audio_enable,pair_mode,selected_valid;
 wire [47:0] clip_count_snapshot,simulator_phase;
 wire [2:0] clip_flags,selected_channel;
 wire [383:0] tune_phases;
 wire [31:0] pre_gains,post_gains,audio_gains;
 wire [7:0] lsb_modes;
 wire signed [13:0] selected_sample;
 reg test_passed=0;
 receiver_control_8ch_bd dut(.*);
 integer c;
 task snapshot(input integer ch,input integer stage,input integer expected);
  begin
   @(negedge clk128);capture_channel=ch;clip_count_select=stage;clip_count_req=~clip_count_req;
   wait(clip_count_ack==clip_count_req);#1;
   if(clip_count_snapshot!==expected)$fatal(1,"Counter mismatch channel %d stage %d got %d expected %d",ch,stage,clip_count_snapshot,expected);
  end
 endtask
 initial begin
  for(c=0;c<8;c=c+1)begin
   receiver_banks[c*112 +: 112]={4'(c+2),4'(c+1),4'(c),2'(c%4),48'd12345,48'(c+100),2'b11};
  end
  repeat(10)@(negedge clk128);
  stream_open=1;repeat(5)@(negedge clk128);config_toggle=1;
  wait(config_ack);#1;
  if(!config_ack)$fatal(1,"Configuration did not apply during snapshot");
  stream_open=0;audio_open=1;
  if(!config_ack)$fatal(1,"Configuration did not apply during tagged audio streaming");
  for(c=0;c<8;c=c+1)begin
   if(tune_phases[c*48 +: 48]!==48'(c+100))$fatal(1,"Channel tuning bank crossed");
   if(pre_gains[c*4 +: 4]!==4'(c) || post_gains[c*4 +: 4]!==4'(c+1) || audio_gains[c*4 +: 4]!==4'(c+2))$fatal(1,"Gain bank crossed");
  end
  if(!active_external || selected_sample!==external_sample || simulator_phase!=12345)$fatal(1,"Shared ADC/simulator settings mismatch");
  @(negedge clk128);pre_clip=8'h04;post_clip=1;post_clip_channel=5;audio_clip=1;audio_clip_channel=7;
  repeat(5)@(negedge clk128);pre_clip=0;post_clip=0;audio_clip=0;
  snapshot(2,0,5);snapshot(5,1,5);snapshot(7,2,5);snapshot(1,0,0);snapshot(7,0,0);
  capture_channel=7;#1;if(clip_flags!=4)$fatal(1,"Clip flags attributed to wrong channel");
  config_toggle=0;wait(!config_ack);repeat(3)@(negedge clk128);snapshot(7,2,0);
  $display("PASS: atomic 8-channel configuration, live snapshot/audio update, independent tuning/gain banks, per-channel clip counts, commit reset");
  test_passed=1;#1;$finish;
 end
 initial begin #100000;$fatal(1,"Control test timeout");end
endmodule
