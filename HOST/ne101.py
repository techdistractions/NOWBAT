# Normalize the raw linked NE to the early Windows profile observed in P091.
# Do not change segment addresses, imports, relocations or entry point.
import struct, sys
from pathlib import Path
from iconbuild import details, u16

def normalize(raw):
    b=bytearray(raw); h,shift,segs=details(b)
    print('Raw NE: target=%d version=%04X shift=%d segments=%d CS=%d SS=%d' % (b[h+0x36],u16(b,h+0x3e),shift,len(segs),u16(b,h+0x16),u16(b,h+0x1a)))
    if shift!=4 or len(segs)!=2 or u16(b,h+0x0e)!=2 or u16(b,h+0x16)!=1:
        raise ValueError('Expected two-segment early NE with 16-byte alignment')
    if u16(b,h+0x14)!=0 or u16(b,h+0x18)!=0 or u16(b,h+0x1a)!=2:
        raise ValueError('Unexpected startup or stack layout')
    if u16(b,h+0x24)>u16(b,h+0x26): raise ValueError('Invalid resource table')
    if struct.unpack_from('<I',b,h+8)[0]: raise ValueError('Nonzero NE checksum')
    for i,(p,off,size) in enumerate(segs):
        flags=u16(b,p+4)
        if flags&1!=i or flags&8 or not flags&0x100 or off+size+2>len(b):
            raise ValueError('Unexpected segment type or relocation layout')
        end=off+size+2+8*u16(b,off+size)
        if end>len(b): raise ValueError('Truncated relocation records')
        # P091 early Windows segment flags: code 0D60, data 0D41.
        struct.pack_into('<H',b,p+4,(0x0d60,0x0d41)[i])
    struct.pack_into('<H',b,h+0x0c,2)
    b[h+0x36]=0
    b[h+0x37]=0
    struct.pack_into('<H',b,h+0x3e,0)
    return bytes(b)

if __name__=='__main__':
    p=Path(sys.argv[1]); p.write_bytes(normalize(p.read_bytes()))
    print('WIN101 NE profile: target 0, version 0, alignment 16, two segments')
