//아웃풋 채널 값들 합산 + bias 
//activation func 
`include "timescale.vh"
module cnn_core(clk, reset, i_valid, i_soft_reset, i_bias, i_fmap, i_weight, o_valid, o_add_bias);

`include "defines_cnn_core.vh"

localparam LATENCY = 1;
input                   clk;
input                   reset;
input                   i_valid;
input   [I_F_BW-1 : 0]  i_fmap      [KY-1 : 0][KX-1 : 0][CI-1 : 0];
input   [W_BW-1 : 0]    i_weight    [KY-1 : 0][KX-1 : 0][CI-1 : 0][CO-1 : 0];
input                   i_soft_reset;
input   [B_BW-1 : 0]    i_bias      [CO-1 : 0];              

output  [AB_BW-1 : 0]   o_add_bias  [CO-1 : 0];
output                  o_valid;

//en operation
reg     [LATENCY-1 : 0] r_valid;
wire    [CO-1 : 0]      w_ci_out_valid;

always @(posedge clk or negedge reset)begin
    if(!reset)begin
        r_valid <= {LATENCY{1'b0}};
    end
    else if(i_soft_reset)begin
        r_valid <= {LATENCY{1'b0}};
    end
    else begin
        r_valid[LATENCY-1] <= &w_ci_out_valid;
    end
end


//instance cnn_acc_ci

genvar co, kx, ky, ci;
wire [ACI_BW-1 : 0] w_acc_ci[CO-1 : 0];
wire [CO-1 : 0]     w_ci_in_valid;
generate
    for(co = 0; co<CO; co = co+1) begin
        wire [I_F_BW-1 : 0]  w_fmap      [KY-1 : 0][KX-1 : 0][CI-1 : 0];
        wire [W_BW-1 : 0]    w_weight    [KY-1 : 0][KX-1 : 0][CI-1 : 0];
        assign w_fmap = i_fmap;
        for (ky = 0; ky < KY; ky++) begin
            for (kx = 0; kx < KX; kx++) begin
                for (ci = 0; ci < CI; ci++) begin
                    assign w_weight[ky][kx][ci] = i_weight[ky][kx][ci][co];
                end
            end
        end
        assign w_ci_in_valid[co] = i_valid;
        cnn_acc_ci u_cnn_acc_ci(
            .clk            (clk                ),
            .reset          (reset              ), 
            .i_fmap         (w_fmap             ), 
            .i_weight       (w_weight           ), 
            .i_soft_reset   (i_soft_reset       ),
            .i_valid        (w_ci_in_valid[co]  ),
            .o_valid        (w_ci_out_valid[co] ),
            .o_acc_ci       (w_acc_ci[co]       )    
        );
    end
endgenerate 
// co + bias
reg     [AB_BW-1 : 0]  r_add_bias   [CO-1 : 0];
reg     [AB_BW-1 : 0]  add_bias     [CO-1 : 0];

generate
    always @(*) begin
        for(integer co = 0; co < CO; co = co + 1)
            add_bias[co] = i_bias[co] + w_acc_ci[co];
    end

    always @(posedge clk or negedge reset) begin
        if(!reset) begin
            for(integer i = 0; i < CO; i = i + 1)
                r_add_bias[i] <= {AB_BW{1'b0}};
        end
        else if(i_soft_reset) begin
            for(integer i = 0; i < CO; i = i + 1)
                r_add_bias[i] <= {AB_BW{1'b0}};
        end
        else if(&w_ci_out_valid) begin
            for(integer i = 0; i < CO; i = i + 1)
                r_add_bias[i] <= add_bias[i];
        end
    end
endgenerate

assign o_add_bias = r_add_bias;
assign o_valid  = r_valid[LATENCY-1];

endmodule