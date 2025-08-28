//각 인풋채널의 커널연산 값 합산 
// 커널 연산 +
//input 
`include "timescale.vh"
module cnn_acc_ci(clk, reset, i_valid, i_soft_reset, i_fmap, i_weight, o_valid, o_acc_ci);

`include "defines_cnn_core.vh"

localparam LATENCY = 1;
input                   clk;
input                   reset;
input                   i_valid;
input   [I_F_BW-1 : 0]  i_fmap      [KY-1 : 0][KX-1 : 0][CI-1 : 0];
input   [W_BW-1 : 0]    i_weight    [KY-1 : 0][KX-1 : 0][CI-1 : 0];
input                   i_soft_reset;

output  [ACI_BW-1 : 0]  o_acc_ci;
output                  o_valid;

//en operation
wire    [LATENCY-1 : 0] ce;
reg     [LATENCY-1 : 0] r_valid;
wire    [CI-1 : 0]      w_k_out_valid;

always @(posedge clk or negedge reset)begin
    if(!reset)begin
        r_valid <= {LATENCY{1'b0}};
    end
    else if(i_soft_reset)begin
        r_valid <= {LATENCY{1'b0}};
    end
    else begin
        r_valid[LATENCY-1] <= &w_k_out_valid;
    end
end

assign ce = r_valid;
//instance cnn_kernel

genvar ci, kx, ky;
wire [AK_BW-1 : 0]  w_acc_kernel[CI-1 : 0];
wire [CI-1 : 0]     w_k_in_valid;
generate
    for(ci = 0; ci<CI; ci = ci+1) begin
        wire [I_F_BW-1 : 0]  w_fmap      [KY-1 : 0][KX-1 : 0];
        wire [W_BW-1 : 0]    w_weight    [KY-1 : 0][KX-1 : 0];
        for (ky = 0; ky < KY; ky++) begin
            for (kx = 0; kx < KX; kx++) begin
                assign w_fmap[ky][kx] = i_fmap[ky][kx][ci];
                assign w_weight[ky][kx] = i_weight[ky][kx][ci];
            end
        end
        assign w_k_in_valid[ci] = i_valid;
        cnn_kernel u_cnn_kernel(
            .clk            (clk                ),
            .reset          (reset              ), 
            .i_fmap         (w_fmap             ), 
            .i_weight       (w_weight           ), 
            .i_soft_reset   (i_soft_reset       ),
            .i_valid        (w_k_in_valid[ci]   ),
            .o_valid        (w_k_out_valid[ci]  ),
            .o_acc_kernel   (w_acc_kernel[ci]   )    
        );
    end
endgenerate 
// acc all channel Input value
reg     [ACI_BW-1 : 0]  r_acc_ci;
reg     [ACI_BW-1 : 0]  acc_ci;
/*generate
    for(ci = 0; ci<CI; ci = ci+1) begin
        assign w_acc_ci = w_acc_ci + w_acc_kernel[ci];
        always @(posedge clk or negedge reset)begin
            r_acc_ci <= w_acc_ci;
        end
    end
endgenerate */

generate
    always @(*)begin
        acc_ci = {ACI_BW{1'b0}};
        for(integer ci = 0; ci<CI; ci = ci+1) begin
            acc_ci = acc_ci + w_acc_kernel[ci];
        end
    end

    always @(posedge clk or negedge reset)begin
        if(!reset) begin
            r_acc_ci <= {ACI_BW{1'b0}};
        end
        else if(i_soft_reset)begin
            r_acc_ci <= {ACI_BW{1'b0}};
        end
        else if(&w_k_out_valid)begin
            r_acc_ci <= acc_ci;
        end 
    end
endgenerate 
    
assign o_acc_ci = r_acc_ci;
assign o_valid  = r_valid[LATENCY-1];

endmodule