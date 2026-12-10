// Banked memory register protocol, separated from the vendor AXI wrapper.
module ssb_registers_16ch_bd(
 input wire bus_clk,user_w_mem_8_wren,user_r_mem_8_rden,
 input wire [4:0] user_mem_8_addr,
 input wire [7:0] user_w_mem_8_data,
 input wire user_r_read_8_open,user_r_read_32_open,audio_open,audio_overflow_sync,
 input wire config_ack,clip_count_ack,ft8_ack,
 input wire [2:0] clip_flags,
 input wire [47:0] clip_count_snapshot,
 output wire [7:0] user_r_mem_8_data,
output wire [111:0] receiver_config,
output reg [1791:0] receiver_banks={2{896'h000871353f7ced91c12f1a9fbe7a000871353f7ced91512f1a9fbe7a000871353f7ced9121999999999a000871353f7ced90e12f1a9fbe7a000871353f7ced90a22d0e56041a000871353f7ced90712f1a9fbe7a000871353f7ced90392b020c49be000871353f7ced901d70a3d70a3e}},
output reg [3:0] capture_channel=0,
output reg [3:0] pan_gain_shift=0,
output reg capture_wideband=0,
output reg config_toggle=0,
output reg clip_count_req=0,
output reg [1:0] clip_count_select=0,
output reg [236:0] ft8_symbols=237'h0ae10b50084c130e2cb28b99104cae10ba13850c341f79459959cb0ae10b,
output reg ft8_commit=0
);
   reg [239:0] ft8_shadow=240'h0ae10b50084c130e2cb28b99104cae10ba13850c341f79459959cb0ae10b;
   reg [4:0] ft8_index=0;
   (* ASYNC_REG="TRUE" *) reg ft8_ack_meta=0,ft8_ack_sync=0;
   always @(posedge bus_clk) begin
    ft8_ack_meta<=ft8_ack;ft8_ack_sync<=ft8_ack_meta;
   end
   reg [7:0] demoarray[0:31];
   reg [7:0] mem_8_data_reg;

   assign user_r_mem_8_data = mem_8_data_reg;


   // Shadow bytes are committed atomically by writing byte 2. Byte 3 is a
   // read-only protocol marker; frequencies are little-endian phase increments.
   assign receiver_config=receiver_banks[capture_channel*112 +: 112];
   (* ASYNC_REG="TRUE" *) reg cfg_ack_meta=0,cfg_ack_sync=0;
   // Control is intentionally live: neither the tagged-audio transport nor a
   // finite snapshot blocks selection or a commit.  Software must discard a
   // snapshot that overlaps a control change.
   wire config_ready=cfg_ack_sync==config_toggle;
   integer bank;
   reg [1:0] shadow_flags=0;
   reg [1:0] shadow_mode=2;
   reg [47:0] shadow_tune=48'd8092405580431;
   reg [47:0] shadow_sim=48'd31118378089316;
 reg [3:0] shadow_pre_gain=0,shadow_post_gain=0,shadow_audio_gain=0;
 (* ASYNC_REG="TRUE" *) reg [2:0] clip_meta=0,clip_sync=0;
   (* ASYNC_REG="TRUE" *) reg clip_count_ack_meta=0,clip_count_ack_sync=0;
   always @(posedge bus_clk) begin
    cfg_ack_meta<=config_ack;cfg_ack_sync<=cfg_ack_meta;
    if(user_w_mem_8_wren) begin
     demoarray[user_mem_8_addr]<=user_w_mem_8_data;
     case(user_mem_8_addr)
      17: ft8_index<=user_w_mem_8_data[4:0];
      18: if(ft8_index<30) ft8_shadow[ft8_index*8 +: 8]<=user_w_mem_8_data;
      19: if(ft8_ack_sync==ft8_commit) begin
       ft8_symbols<=ft8_shadow[236:0];ft8_commit<=~ft8_commit;
      end
      // Byte 20 is shared snapshot control: bit 4 selects raw-ADC
      // wideband capture; bits 3:0 are the panadapter post-DDC gain.
      20: begin pan_gain_shift<=user_w_mem_8_data[3:0]; capture_wideband<=user_w_mem_8_data[4]; end
      16: if(config_ready && clip_count_ack_sync==clip_count_req)begin
       capture_channel<=user_w_mem_8_data[3:0];
       shadow_flags<=receiver_banks[user_w_mem_8_data[3:0]*112 +: 2];
       shadow_tune<=receiver_banks[user_w_mem_8_data[3:0]*112+2 +: 48];
       shadow_sim<=receiver_banks[50 +: 48];
       shadow_mode<=receiver_banks[user_w_mem_8_data[3:0]*112+98 +: 2];
       shadow_pre_gain<=receiver_banks[user_w_mem_8_data[3:0]*112+100 +: 4];
       shadow_post_gain<=receiver_banks[user_w_mem_8_data[3:0]*112+104 +: 4];
       shadow_audio_gain<=receiver_banks[user_w_mem_8_data[3:0]*112+108 +: 4];
      end
      0: shadow_flags[0]<=user_w_mem_8_data[0];
      1: shadow_mode<=user_w_mem_8_data[1:0];
      2: if(config_ready)begin
       for(bank=0;bank<16;bank=bank+1)begin
        receiver_banks[bank*112]<=shadow_flags[0];
        receiver_banks[bank*112+50 +: 48]<=shadow_sim;
        // Use a static write slice per bank instead of a variable-width
        // indexed part-select. The dynamic write created a large decoder and
        // high-fanout path from capture_channel across the entire bank bus.
        if(capture_channel==bank)
         receiver_banks[bank*112 +: 112]<={shadow_audio_gain,shadow_post_gain,shadow_pre_gain,shadow_mode,shadow_sim,shadow_tune,(|shadow_mode),shadow_flags[0]};
       end
       config_toggle<=~config_toggle;
      end
      21: shadow_pre_gain<=user_w_mem_8_data[3:0];
      22: shadow_post_gain<=user_w_mem_8_data[3:0];
      23: shadow_audio_gain<=user_w_mem_8_data[3:0];
      25: if(clip_count_ack_sync==clip_count_req) begin
       clip_count_select<=user_w_mem_8_data[1:0];clip_count_req<=~clip_count_req;
      end
      default: begin
       if(user_mem_8_addr>=4 && user_mem_8_addr<10)
        shadow_tune[(user_mem_8_addr-4)*8 +: 8]<=user_w_mem_8_data;
       if(user_mem_8_addr>=10 && user_mem_8_addr<16)
        shadow_sim[(user_mem_8_addr-10)*8 +: 8]<=user_w_mem_8_data;
      end
     endcase
    end
    if(user_r_mem_8_rden) begin
     case(user_mem_8_addr)
      0:mem_8_data_reg<={7'b0,receiver_config[0]};
      1:mem_8_data_reg<={6'b0,receiver_config[99:98]};
      // No stream interlock: bit 2 remains zero for protocol compatibility.
      2:mem_8_data_reg<={5'b0,1'b0,!config_ready,config_toggle};
      3:mem_8_data_reg<=8'he8;
      21:mem_8_data_reg<={4'b0,receiver_config[103:100]};
      22:mem_8_data_reg<={4'b0,receiver_config[107:104]};
      23:mem_8_data_reg<={4'b0,receiver_config[111:108]};
      24:mem_8_data_reg<={3'b0,clip_count_ack_sync,clip_count_req,clip_sync};
      25:mem_8_data_reg<={6'b0,clip_count_select};
      17:mem_8_data_reg<={3'b0,ft8_index};
      18:mem_8_data_reg<=ft8_index<30 ? ft8_shadow[ft8_index*8 +: 8] : 8'b0;
      19:mem_8_data_reg<={6'b0,ft8_ack_sync,ft8_commit};
      20:mem_8_data_reg<={3'b111,capture_wideband,pan_gain_shift};
      16:mem_8_data_reg<={audio_overflow_sync,3'b0,capture_channel};
      default:begin
       if(user_mem_8_addr>=26 && user_mem_8_addr<32)
        mem_8_data_reg<=clip_count_snapshot[(user_mem_8_addr-26)*8 +: 8];
       else if(user_mem_8_addr>=4 && user_mem_8_addr<16)
        mem_8_data_reg<=receiver_config[2+(user_mem_8_addr-4)*8 +: 8];
       else mem_8_data_reg<=demoarray[user_mem_8_addr];
      end
     endcase
    end
   clip_meta<=clip_flags;clip_sync<=clip_meta;
   clip_count_ack_meta<=clip_count_ack;clip_count_ack_sync<=clip_count_ack_meta;
   end

endmodule
