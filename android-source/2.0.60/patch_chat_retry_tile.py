#!/usr/bin/env python3
"""Precisely patch the existing owner-authorized Android 2.0.59 classes3.dex.
No unrelated native methods or persisted data changed. No signer handling.
"""
import hashlib, struct,zlib,sys
EXPECTED='30344261e68accbf1d7a31cd5d21a060add0456096b0465fec734865b66f6ea8'
def u32(b,i): return struct.unpack_from('<I',b,i)[0]
def read_uleb(b,i):
    v=0
    for n in range(5):
        x=b[i+n];v|=(x&127)<<(7*n)
        if not x&128:return v,i+n+1
    raise ValueError('overlength uleb')
def patch(data):
    assert hashlib.sha256(data).hexdigest()==EXPECTED
    b=bytearray(data)
    string_cnt,string_off=struct.unpack_from('<II',b,0x38)
    types_cnt,types_off=struct.unpack_from('<II',b,0x40)
    class_cnt,class_off=struct.unpack_from('<II',b,0x60)
    def string_at(i):
        off=u32(b,string_off+4*i);length,start=read_uleb(b,off);end=b.index(0,start)
        return length,start,end,bytes(b[start:end]).decode('utf-8')
    def type_at(i):return string_at(u32(b,types_off+4*i))[3]
    # Allow only same-package static access to the existing private pending-path
    # helper (no public API). It computes the same account/conversation path.
    found=False
    for i in range(class_cnt):
        p=class_off+32*i
        if type_at(u32(b,p))!='Lcom/dubaocheng/toolkit/ChatPhotoV2;':continue
        p=u32(b,p+24)
        sizes=[]
        for _ in range(4):v,p=read_uleb(b,p);sizes.append(v)
        for _ in range(sizes[0]+sizes[1]):
            _,p=read_uleb(b,p);_,p=read_uleb(b,p)
        idx=0
        for _ in range(sizes[2]):
            diff,p=read_uleb(b,p);idx+=diff
            afpos=p;flags,p=read_uleb(b,p)
            code,p=read_uleb(b,p)
            if idx==0x2aa:
                assert flags==0xa and p>afpos and b[afpos]==0x0a and code==0x16edc
                b[afpos]=0x08;found=True;break
    assert found
    # Exact 20 code unit window in ChatActions.install, original fourth tile.
    start=0x10eb4;end=0x10edc
    old=bytes.fromhex('22095e0070402b01190a12131a04e00407a27708a20102000c027110a3010a000c036e30bf002f03')
    # Replace with:
    # File p=ChatPhotoV2.pending(scope.a,scope.owner,scope.thread);
    # if(p.isFile()) ChatActions.lambda$10(chat,scope,collapseRunnable);
    # Existing retry routine already checks current scope/selecting and uses
    # null image bytes to repeat only the previously staged UUID request.
    new=bytes.fromhex('54a28c0054a3930054a498007130aa0232040c026e101b0302000a023802060071307b01a1000000')
    assert len(old)==len(new)==end-start and b[start:end]==old
    b[start:end]=new
    # Update user-facing instructions without changing offsets or string ordering.
    strings={
      0x4ac:('未能确认发送，不要重复选图，可点「＋ → 重试发图」。','未能确认发送，不要重复选图， 重进会话后可自动重试。 '),
      0x4af:('本会话还有一张未确认的图片，请先重试。','本会话还有未确认图片，请重进会话重试。'),
      0x4c1:('照片已发出，本机副本未能保存；可重试保存原记录。','照片已发出，本机副本未能保存；重进会话后可补取。'),
      0x4c2:('照片已发出；本机副本可用「重试发图」补取。','照片已发出；重新进入会话后可补取本机副本。'),
    }
    for idx,(oldstr,newstr) in strings.items():
        n,p,q,s=string_at(idx);raw=newstr.encode('utf-8')
        assert s==oldstr and n==len(newstr) and q-p==len(raw)
        assert string_at(idx-1)[3]<newstr<string_at(idx+1)[3]
        b[p:q]=raw
    # DEX header SHA1 and Adler32 must cover the final bytes.
    b[12:32]=hashlib.sha1(b[32:]).digest()
    struct.pack_into('<I',b,8,zlib.adler32(b[12:])&0xffffffff)
    assert len(b)==len(data)
    return bytes(b)
if __name__=='__main__':
    from pathlib import Path
    assert len(sys.argv)==3
    data=patch(Path(sys.argv[1]).read_bytes())
    Path(sys.argv[2]).write_bytes(data)
    print('Patched classes3.dex SHA-256:',hashlib.sha256(data).hexdigest())
