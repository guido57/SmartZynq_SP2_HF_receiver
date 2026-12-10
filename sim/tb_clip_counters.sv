`timescale 1ns/1ps
module tb_clip_counters;
 reg clk128=0; always #4 clk128=~clk128;
 reg locked=1,stream_open=0,config_toggle=0;
 reg [111:0] receiver_config=0;
 reg signed [13:0] simulated_sample=0,external_sample=0;
 reg simulated_valid=0,external_valid=0;
 reg pre_clip=0,post_clip=0,audio_clip=0,clip_count_req=0;
 reg [1:0] clip_count_select=0;
 wire clip_count_ack; wire [47:0] clip_count_snapshot;
 wire [2:0] clip_flags;
 wire simulator_run,active_external,capture_open,iq_mode,audio_enable,lsb_mode,pair_mode;
 wire [47:0] simulator_phase,tune_phase;
 wire [3:0] pre_gain_shift,post_gain_shift,audio_gain_shift;
 wire signed [13:0] selected_sample; wire selected_valid;
 adc_source_control_ssb_bd dut(.*);
 task snapshot(input [1:0] which,input [47:0] expected);
  begin
   @(negedge clk128);clip_count_select=which;clip_count_req=~clip_count_req;
   wait(clip_count_ack==clip_count_req);#1;
   if(clip_count_snapshot!==expected) $fatal(1,"stage %d expected %d got %d",which,expected,clip_count_snapshot);
  end
 endtask
 initial begin
  repeat(3) @(negedge clk128);
  pre_clip=1;post_clip=1;audio_clip=1;
  @(negedge clk128);post_clip=0;audio_clip=0;
  @(negedge clk128);pre_clip=0;
  snapshot(0,2);snapshot(1,1);snapshot(2,1);
  @(negedge clk128);config_toggle=~config_toggle;
  repeat(5) @(negedge clk128);
  snapshot(0,0);snapshot(1,0);snapshot(2,0);
  $display("PASS: per-stage clip counts, coherent selection, reset on commit");
  $finish;
 end
 initial begin #10000;$fatal(1,"timeout");end
endmodule
