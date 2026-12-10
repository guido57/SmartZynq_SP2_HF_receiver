`timescale 1ns/1ps
module tb_ssb_8ch_registers;
 reg bus_clk=0;always #5 bus_clk=~bus_clk;
 reg user_w_mem_8_wren=0,user_r_mem_8_rden=0;
 reg [4:0] user_mem_8_addr=0;
 reg [7:0] user_w_mem_8_data=0;
 reg user_r_read_8_open=0,user_r_read_32_open=0,audio_open=0,audio_overflow_sync=0;
 reg config_ack=0,clip_count_ack=0,ft8_ack=0;
 reg [2:0] clip_flags=0;
 reg [47:0] clip_count_snapshot=0;
 wire [7:0] user_r_mem_8_data;
 wire [111:0] receiver_config;
 wire [895:0] receiver_banks;
 wire [2:0] capture_channel;
 wire config_toggle,clip_count_req,ft8_commit;
 wire [1:0] clip_count_select;
 wire [236:0] ft8_symbols;
 reg test_passed=0;
 ssb_registers_8ch_bd dut(.*);
 task put(input integer addr,input integer value);
  begin
   @(negedge bus_clk);user_mem_8_addr=addr;user_w_mem_8_data=value;user_w_mem_8_wren=1;
   @(negedge bus_clk);user_w_mem_8_wren=0;
  end
 endtask
 task get(input integer addr,input integer expected);
  begin
   @(negedge bus_clk);user_mem_8_addr=addr;user_r_mem_8_rden=1;
   @(negedge bus_clk);user_r_mem_8_rden=0;
   if(user_r_mem_8_data!==expected)$fatal(1,"Register %d got %h expected %h",addr,user_r_mem_8_data,8'(expected));
  end
 endtask
 reg [895:0] before_banks;
 reg [111:0] before_ch0;
 initial begin
  repeat(5)@(negedge bus_clk);
  get(3,8'he8);get(16,0);before_ch0=receiver_config;
  put(16,5);get(16,5);
  put(4,8'h56);put(5,8'h34);put(6,8'h12);put(7,0);put(8,0);put(9,0);
  put(21,3);put(22,4);put(23,5);put(1,3);
  before_banks=receiver_banks;
  put(2,1);
  if(receiver_banks[5*112+2 +: 48]!=48'h123456 || receiver_config[111:100]!=12'h543 || receiver_config[99:98]!=3)$fatal(1,"Wrong committed selected channel");
  if(receiver_banks[0 +: 112]!==before_ch0)$fatal(1,"Commit changed another channel");
  get(2,3); // pending ACK, toggle=1
  before_banks=receiver_banks;
  put(4,8'h99);put(2,1);put(16,2);
  if(receiver_banks!==before_banks || capture_channel!=5)$fatal(1,"Busy commit/selector interlock failed");
  config_ack=1;repeat(5)@(negedge bus_clk);get(2,1);
  user_r_read_8_open=1;put(16,2);put(4,8'h99);put(2,1);
  if(capture_channel!=2 || receiver_banks[2*112+2 +: 8]!=8'h99)$fatal(1,"Audio-open live commit failed");
  before_banks=receiver_banks;
  user_r_read_8_open=0;user_r_read_32_open=1;put(16,5);put(4,8'h77);put(2,1);
  if(capture_channel!=5 || receiver_banks[5*112+2 +: 8]!=8'h77)$fatal(1,"Snapshot-open live commit failed");
  user_r_read_32_open=0;
  put(16,5); // Reload shadows from the live snapshot-open commit.
  get(4,8'h77);put(0,1);put(10,8'hab);put(2,1);
  for(integer ch=0;ch<8;ch=ch+1)begin
   if(receiver_banks[ch*112]!==1'b1 || receiver_banks[ch*112+50 +: 8]!=8'hab)$fatal(1,"Shared source/simulator setting was not broadcast");
   if(ch!=5 && receiver_banks[ch*112+2 +: 48]!==before_banks[ch*112+2 +: 48])$fatal(1,"Global commit altered another tuner");
  end
  $display("PASS: E8 marker, channel-bank selection/readback, independent atomic writes, config ACK, live audio/snapshot commit, shared-source broadcast");
  test_passed=1;#1;$finish;
 end
 initial begin #100000;$fatal(1,"Register test timeout");end
endmodule
