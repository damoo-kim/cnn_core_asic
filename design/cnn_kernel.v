// 커널 연산 +
//input 
`include "timescale.vh"
module cnn_kernel(clk, reset, i_fmap, i_soft_reset, i_valid, o_valid, i_weight, o_acc_kernel);

`include "defines_cnn_core.vh"

localparam LATENCY = 2;
input                   clk;
input                   reset;
input   [I_F_BW-1 : 0]  i_fmap      [KY-1 : 0][KX-1 : 0];
input   [W_BW-1 : 0]    i_weight    [KY-1 : 0][KX-1 : 0];
input                   i_soft_reset;
input                   i_valid;

output                  o_valid;
output  [AK_BW-1 : 0]   o_acc_kernel;

//en operation
wire    [LATENCY-1 : 0] ce;
reg     [LATENCY-1 : 0] r_valid;
always @(posedge clk or negedge reset)begin
    if(!reset)begin
        r_valid <= {LATENCY{1'b0}};
    end
    else if(i_soft_reset)begin
        r_valid <= {LATENCY{1'b0}};
    end
    else begin
        r_valid[LATENCY-2] <= i_valid;
        r_valid[LATENCY-1] <= r_valid[LATENCY-2];
    end
end

assign ce = r_valid;
//function (fmap*weight)
wire    [AK_BW-1 : 0]   mul         [KY-1 : 0][KX-1 : 0];
reg     [AK_BW-1 : 0]   reg_mul     [KY-1 : 0][KX-1 : 0];

genvar kx,ky;
generate
    for(kx = 0; kx<KX; kx = kx+1) begin
        for(ky = 0; ky<KY; ky = ky+1) begin
            assign mul[ky][kx] = i_fmap[ky][kx]*i_weight[ky][kx];

            always @(posedge clk or negedge reset)begin
                if(!reset) begin
                    reg_mul[ky][kx] <= {M_BW{1'b0}};
                end
                else if(i_soft_reset)begin
                    reg_mul[ky][kx] <= {M_BW{1'b0}};
                end
                else if(i_valid)begin
                    reg_mul[ky][kx] <= mul[ky][kx];
                end
            end
        end
    end
endgenerate 
// function acc all val
reg     [AK_BW-1 : 0]   acc;
reg     [AK_BW-1 : 0]   reg_acc;
generate
    always @(*)begin
        acc = {AK_BW{1'b0}};
        for(integer kx = 0; kx<KX; kx = kx+1) begin
            for(integer ky = 0; ky<KY; ky = ky+1) begin
                acc = acc+reg_mul[ky][kx];
            end
        end
    end
    always @(posedge clk or negedge reset)begin
        if(!reset) begin
            reg_acc <= {AK_BW{1'b0}};
        end
        else if(i_soft_reset)begin
            reg_acc <= {AK_BW{1'b0}};
        end
        else if(ce[LATENCY-2])begin
            reg_acc <= acc;
        end  
    end
endgenerate 

assign  o_acc_kernel    = reg_acc;
assign  o_valid         = r_valid[LATENCY-1]; 
endmodule