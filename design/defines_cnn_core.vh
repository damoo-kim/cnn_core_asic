parameter   CI          = 3; // number of channel input
parameter   CO          = 16;// number of channel outout
parameter   KX          = 3; // number of kernel x
parameter   KY          = 3; //number of kernel y

parameter   I_F_BW      = 8; // input feature bandwidth
parameter   W_BW        = 8; // weighte param bandwidth
parameter   B_BW        = 8; // bias param bandwidth

parameter   M_BW        = 16;// output of cnn_kernel
parameter   AK_BW       = 20;// acc kernel value   
parameter   ACI_BW      = 22;// acc CI value    
parameter   AB_BW       = 23;// ACI + bias    
parameter   O_F_BW      = 23;// activation func

parameter   O_F_ACC_BW  = 27;// for debugging