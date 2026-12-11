package com.dubaocheng.toolkit;

final class UpdateProgress {
    private UpdateProgress() {}
    static long bytes(long received, long size) {
        return Math.max(0, Math.min(received, size));
    }
    static int percent(long received, long size) {
        if (size <= 0) return 0;
        return (int)Math.min(100, Math.floor((double)bytes(received,size)*100.0/size));
    }
    static String pauseMessage(int reason) {
        switch (reason) {
            case 1: return "网络不稳定，系统将重试";
            case 2: return "等待网络连接";
            case 3: return "等待 Wi-Fi";
            default: return "下载暂时暂停，等待系统恢复";
        }
    }
}
