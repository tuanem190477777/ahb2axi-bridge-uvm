// Byte memory. Bytes that were never written have a value made from the address.
class axi_mem extends uvm_object;

    `uvm_object_utils(axi_mem)

    protected bit [7:0] bytes[bit [31:0]];

    function new(string name = "axi_mem");
        super.new(name);
    endfunction

    function void clear();
        bytes.delete();
    endfunction

    function void write(bit [31:0] addr, bit [31:0] data, bit [3:0] strb);
        for (int i = 0; i < 4; i++)
            if (strb[i])
                bytes[{addr[31:2], 2'(i)}] = data[8*i +: 8];
    endfunction

    function bit [31:0] read(bit [31:0] addr);
        bit [31:0] a;
        for (int i = 0; i < 4; i++) begin
            a = {addr[31:2], 2'(i)};
            read[8*i +: 8] = bytes.exists(a) ? bytes[a] : (a[7:0] ^ a[15:8] ^ a[31:24] ^ 8'h5a);
        end
    endfunction

endclass
