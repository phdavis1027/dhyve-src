set non-stop off
set displaced-stepping off
set debug remote 1

# Load symbols from the kernel ELF, and offset them by its entrypoint
symbol-file -o 0x100000 /workspaces/phillipdavis/build/images/vmlinux-dhyve-compressed

define symbols-relocated
	symbol-file -o $rbx /workspaces/phillipdavis/build/images/vmlinux-dhyve-compressed
end

define symbols-decompressed
	symbol-file /workspaces/phillipdavis/build/images/vmlinux-dhyve
end

target remote localhost:1234

