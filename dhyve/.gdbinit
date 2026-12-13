# Fancy stack-viewer UI element
source stack_window.py
tui new-layout kernel {-horizontal asm 2 { regs 1 stack 1 } 1} 3 status 0 cmd 1
layout kernel

set non-stop off
set displaced-stepping off
set debug remote 1
set substitute-path /home/builder/cache/build/linux-6.12 /workspaces/phillipdavis/build/images/linux-6.12

# Load symbols from the kernel ELF, and offset them by its entrypoint
symbol-file -o 0x100000 /workspaces/phillipdavis/build/images/vmlinux-dhyve-compressed

define symbols-relocated
	symbol-file -o $rbx /workspaces/phillipdavis/build/images/vmlinux-dhyve-compressed
end

define symbols-decompressed
	symbol-file /workspaces/phillipdavis/build/images/vmlinux-dhyve
end

target remote localhost:1234
