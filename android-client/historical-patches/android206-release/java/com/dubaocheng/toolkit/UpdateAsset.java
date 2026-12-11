package com.dubaocheng.toolkit;

import java.io.*;
import java.net.URI;
import java.security.MessageDigest;
import java.util.Locale;
import javax.net.ssl.HttpsURLConnection;

final class UpdateAsset {
    static final String[] ORIGINS={"https://duyuetong.com","https://dubaocheng.com"};
    static final int MAX_METADATA = 16384;
    private static final long MAX_APK = 256L*1024*1024;
    final long code, size;
    final String version, url, sha;
    UpdateAsset(long code, String version, String url, String sha, long size) throws IOException {
        if (code <= 0 || !allowed(version,url) || !sha.matches("[0-9a-f]{64}") || size <= 0 || size > MAX_APK)
            throw new IOException("invalid release");
        this.code=code; this.version=version; this.url=url; this.sha=sha; this.size=size;
    }
    static boolean allowed(String version,String url) {
        if (version==null || !version.matches("[0-9]{1,4}\\.[0-9]{1,4}\\.[0-9]{1,4}")) return false;
        for (String origin:ORIGINS) if ((origin+"/android-release/BowenToolkit-"+version+".apk").equals(url)) return true;
        return false;
    }
    static HttpsURLConnection connection(String url, String accept) throws IOException {
        HttpsURLConnection c=(HttpsURLConnection)URI.create(url).toURL().openConnection();
        c.setConnectTimeout(12000);
        c.setReadTimeout(18000);
        c.setUseCaches(false);
        c.setInstanceFollowRedirects(false);
        c.setRequestProperty("Accept", accept);
        c.setRequestProperty("Cache-Control","no-cache");
        c.setRequestProperty("Accept-Encoding","identity");
        return c;
    }
    interface Progress { boolean report(long count); }
    private static final class Cancelled extends InterruptedIOException {
        private static final long serialVersionUID=1L;
    }
    boolean newer(long installed) { return code>installed; }
    void fetch(File file,Progress progress) throws Exception {
        boolean complete=false;
        try {
            if (file.exists() && !file.delete()) throw new IOException("cache cleanup");
            for (int attempt=0;attempt<2;attempt++){
                long offset=file.length();
                if(!progress.report(offset)) throw new Cancelled();
                if(offset==size) break;
                try { fetchChunk(file,offset,progress); }
                catch(Cancelled stopped) { throw stopped; }
                catch(IOException failed) { if(attempt==1) throw failed; }
            }
            if (file.length()!=size) throw new IOException("APK incomplete");
            verify(file,progress);
            complete=true;
        } finally { if (!complete) file.delete(); }
    }
    private void fetchChunk(File file,long offset,Progress progress) throws Exception {
        HttpsURLConnection c=connection(url,"application/vnd.android.package-archive, application/octet-stream");
        try {
            if(offset>0) c.setRequestProperty("Range","bytes="+offset+"-");
            int status=c.getResponseCode();
            if(status==200) { offset=0; }
            else if(status==206 && offset>0) {
                if(!("bytes "+offset+"-"+(size-1)+"/"+size).equals(c.getHeaderField("Content-Range")))
                    throw new IOException("unexpected range");
            } else throw new IOException("APK status");
            if(c.getContentEncoding()!=null && !"identity".equalsIgnoreCase(c.getContentEncoding()))
                throw new IOException("APK encoding");
            long declared=c.getContentLengthLong();
            if(declared>=0 && declared!=size-offset) throw new IOException("APK length");
            try(InputStream in=c.getInputStream();FileOutputStream out=new FileOutputStream(file, offset>0)) {
                byte[] b=new byte[65536]; long done=offset;
                for(int n;(n=in.read(b))!=-1;) {
                    done+=n;
                    if(done>size) throw new IOException("APK too large");
                    if(!progress.report(done)) throw new Cancelled();
                    out.write(b,0,n);
                }
                if(done!=size) throw new IOException("APK truncated");
            }
        } finally { c.disconnect(); }
    }
    void verify(File file,Progress progress) throws Exception {
        if(file.length()!=size) throw new IOException("APK length");
        try(InputStream in=new FileInputStream(file)) {
            MessageDigest digest=MessageDigest.getInstance("SHA-256");
            byte[] buf=new byte[65536]; long count=0;
            for(int n;(n=in.read(buf))!=-1;) {
                count+=n;
                if(count>size) throw new IOException("APK length");
                if(!progress.report(size)) throw new Cancelled();
                digest.update(buf,0,n);
            }
            if(count!=size || !sha.equals(hex(digest.digest()))) throw new IOException("APK SHA256");
        }
    }
    static String hex(byte[] value) {
        StringBuilder s=new StringBuilder(value.length*2);
        for(byte b:value) s.append(String.format(Locale.ROOT,"%02x",b&255));
        return s.toString();
    }
}
