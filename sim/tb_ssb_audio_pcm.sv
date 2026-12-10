`timescale 1ns/1ps
// Exercise PCM conversion independently of the Hilbert filter response.
module tb_ssb_audio_pcm;
 reg clk128=0;always #5 clk128=~clk128;
 reg in_valid=0,lsb_mode=0;
 reg signed [23:0] in_i=0,in_q=0;
 reg [3:0] post_gain_shift=0,audio_gain_shift=0;
 wire signed [15:0] audio_out;
 wire clip,audio_clip,out_valid,overrun;
 reg signed [23:0] usb=0,lsb=0;
 reg valid=0;
 reg test_passed=0;
 ssb_demod_bd dut(.*);
 task check(input integer u,input integer l,input bit mode,input integer gain,
            input integer expected,input bit clipped);
  begin
   @(negedge clk128);usb=u;lsb=l;lsb_mode=mode;audio_gain_shift=gain;valid=1;
   @(posedge clk128);#1;
   if(!out_valid || $signed(audio_out)!=expected || audio_clip!==clipped)
    $fatal(1,"PCM mismatch USB=%d LSB=%d mode=%d gain=%d got=%d clip=%b expected=%d clip=%b",u,l,mode,gain,audio_out,audio_clip,expected,clipped);
   @(negedge clk128);valid=0;
   @(posedge clk128);#1;
   if(out_valid || audio_clip)$fatal(1,"Valid/clip not cleared between samples");
  end
 endtask
 initial begin
  force dut.usb_audio=usb;force dut.lsb_audio=lsb;force dut.core_valid=valid;
  check(400,-800,0,0,100,0);
  check(400,-800,1,0,-200,0);
  check(7,0,0,3,8,0); // Divide first, then gain (no fractional bits restored).
  check(-7,0,0,3,-16,0);
  check(131068,0,0,0,32767,0);
  check(-131072,0,0,0,-32768,0);
  check(131072,0,0,0,32767,1);
  check(-131076,0,0,0,-32768,1);
  check(40000,0,0,2,32767,1);
  check(0,-40000,1,2,-32768,1);
  check(8388607,0,0,15,32767,1);
  check(0,-8388608,1,15,-32768,1);
  check(0,0,1,15,0,0);
  $display("PASS: sideband selection, divide-before-gain, PCM16 rails, saturation, maximum gain, valid/clip alignment");
  test_passed=1;$finish;
 end
endmodule
