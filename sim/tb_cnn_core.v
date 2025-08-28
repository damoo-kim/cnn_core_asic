// =============================================================
// tb_cnn_core.sv  (SystemVerilog 테스트벤치)
// =============================================================
`include "timescale.vh"

`define TRACE_IN_FMAP    "./trace/in_fmap.txt"
`define TRACE_IN_WEIGHT  "./trace/in_weight.txt"
`define TRACE_IN_BIAS    "./trace/in_bias.txt"
`define TRACE_OT_RESULT  "./trace/ot_result_rtl.txt"

module tb_cnn_core;
  
  	`include "defines_cnn_core.vh"

  
	integer fp_f, fp_w, fp_b, fp_result;
	integer kx, ky, ich, och;

	reg clk, reset, soft_reset;

	//  i_fmap  : [KY][KX][CI]  (packed 8‑bit)
	reg [I_F_BW-1:0] cnn_fmap   [KY-1:0][KX-1:0][CI-1:0];

	//  i_weight: [KY][KX][CI][CO]
	reg [W_BW-1:0]  cnn_weight  [KY-1:0][KX-1:0][CI-1:0][CO-1:0];

	//  i_bias  : [CO]
	reg [B_BW-1:0]  cnn_bias    [CO-1:0];

	reg             cnn_valid;
	wire  [AB_BW-1:0] cnn_acc_result[CO-1:0];
	wire              cnn_o_valid;

	cnn_core u_cnn_core (
		.clk          (clk),
		.reset        (reset),
		.i_valid      (cnn_valid),
		.i_soft_reset (soft_reset),
		.i_bias       (cnn_bias),
		.i_fmap       (cnn_fmap),
		.i_weight     (cnn_weight),
		.o_valid      (cnn_o_valid),
		.o_add_bias   (cnn_acc_result)
	);

	`ifdef SHM
		initial begin
			$shm_open("waves.shm");  
			$shm_probe("AS");
		end
	`endif


  // Clock Gen (100 MHz = 10 ns period)
  
	always #5 clk = ~clk;

	// ===========================================================
	// TASK : read_trace  텍스트 → 배열
	// ===========================================================
	task automatic read_trace;
		reg  [7:0]  fmap, weight, bias;
		integer     read_och, read_ich, result, dummy;
		begin
		// 1) 파일 열기
		fp_f = $fopen(`TRACE_IN_FMAP  , "r");
		fp_w = $fopen(`TRACE_IN_WEIGHT, "r");
		fp_b = $fopen(`TRACE_IN_BIAS  , "r");

		assert (fp_f && fp_w && fp_b)
			else begin
			$display("[%0t] **ERROR** trace file open failed!", $time);
			$finish;
			end
		$display("[%0t] trace file open success", $time);

		// 2) 데이터 읽어서 배열 채우기
		for (och = 0; och < CO; och++) begin
			for (ich = 0; ich < CI; ich++) begin
			// 좌표 태그 확인
			result = $fscanf(fp_w,"(%d,%d) ", read_och, read_ich);
			if (och != read_och || ich != read_ich) begin
				$display("[%0t] **ERROR** weight tag mismatch", $time);
				$finish;
			end
			if (och == 0) begin
				result = $fscanf(fp_f,"(%d,%d) ", read_och, read_ich);
				if (ich != read_ich) begin
				$display("[%0t] **ERROR** fmap tag mismatch", $time);
				$finish;
				end
			end

			// 픽셀 / 커널 값
			for (ky = 0; ky < KY; ky++) begin
				for (kx = 0; kx < KX; kx++) begin
				// fmap은 och==0 한 번만 읽음
				if (och == 0) begin
					result = $fscanf(fp_f,"%d ", fmap);
					cnn_fmap[ky][kx][ich] = fmap;
				end
				result = $fscanf(fp_w,"%d ", weight);
				cnn_weight[ky][kx][ich][och] = weight;
				end
			end
			if (och == 0) result = $fscanf(fp_f,"\n", dummy);
			result = $fscanf(fp_w,"\n", dummy);
			end
			// bias 한 줄
			result = $fscanf(fp_b,"(%d,0) %d\n", read_och, bias);
			if (och != read_och) begin
			$display("[%0t] **ERROR** bias tag mismatch", $time);
			$finish;
			end
			cnn_bias[och] = bias;
		end

		// 3) 파일 닫기
		$fclose(fp_f);
		$fclose(fp_w);
		$fclose(fp_b);
		end
	endtask

  // ===========================================================
  // TASK : write_result  배열 → 텍스트
  // ===========================================================
	task automatic write_result(input [AB_BW-1 : 0] i_ot_fmap [CO-1 : 0]);
		integer och;
		begin
		fp_result = $fopen(`TRACE_OT_RESULT, "w");
		for (och = 0; och < CO; och++) begin
			$fdisplay(fp_result, "(%0d,0) %0d", och, i_ot_fmap[och]);
			$display ("[%0t]  (och=%0d) result=%0d", $time, och, i_ot_fmap[och]);
		end
		$fclose(fp_result);
		end
	endtask


	initial begin
		clk         = 0;
		reset       = 1;
		soft_reset  = 0;
		cnn_valid   = 0;

		foreach (cnn_weight[ky][kx][ich][och]) cnn_weight[ky][kx][ich][och] = '0;
		foreach (cnn_bias[och])                 cnn_bias[och]                = '0;
		foreach (cnn_fmap[ky][kx][ich])         cnn_fmap[ky][kx][ich]        = '0;

		// 리셋 펄스
		#10  reset = 0;
		#1   reset = 1;
		#9;

		// 입력 읽기 → 배열
		$display("[%0t] READ INPUT", $time);
		read_trace();

		// DUT 구동 시작
		$display("[%0t] START DUT", $time);
		@(posedge clk);
		cnn_valid = 1;

		// 결과 기다림
		wait (cnn_o_valid);

		@(negedge clk);
		cnn_valid = 0;
		$display("[%0t] WRITE OUTPUT", $time);
		write_result(cnn_acc_result);

		#100;
		$display("[%0t] FINISH TB", $time);
		$finish;
	end


	// -----------------------------------------------------------
	//  메인 시퀀스
	// -----------------------------------------------------------
	initial begin
		// 기본값 초기화
		clk         = 0;
		reset       = 1;
		soft_reset  = 0;
		cnn_valid   = 0;
		foreach (cnn_weight[ky][kx][ich][och]) 	cnn_weight[ky][kx][ich][och] = '0;
		foreach (cnn_bias[och])                 cnn_bias[och]                = '0;
		foreach (cnn_fmap[ky][kx][ich])         cnn_fmap[ky][kx][ich]        = '0;

		// 리셋 펄스
		#10  reset = 0;
		#1   reset = 1;
		#9;

		// 입력 읽기 → 배열
		$display("[%0t] READ INPUT", $time);
		read_trace();

		// DUT 구동 시작
		$display("[%0t] START DUT", $time);
		@(posedge clk);
		cnn_valid = 1;

		// 결과 기다림
		wait (cnn_o_valid);

		@(negedge clk);
		cnn_valid = 0;
		$display("[%0t] WRITE OUTPUT", $time);
		write_result(cnn_acc_result);

		#100;
		$display("[%0t] FINISH TB", $time);
		$finish;
	end
endmodule
