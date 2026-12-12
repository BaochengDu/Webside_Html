package com.dubaocheng.toolkit;

import android.net.Uri;
import android.webkit.WebMessage;
import android.webkit.WebMessagePort;
import android.webkit.WebView;
import org.json.JSONObject;

/** Restricted request adapter for a packaged isolated Sudoku asset, never a general API bridge. */
final class SudokuRankBridge {
    private static final String ENDPOINT="/api/game-rank";
    private static final String TOKEN="[A-Za-z0-9_.-]{1,2048}";
    private static boolean sudokuPage(WebView view) {
        if(view==null||view.getUrl()==null)return false;
        Uri url=Uri.parse(view.getUrl());
        return "https".equals(url.getScheme()) &&
            "toolkit-assets.bowen.invalid".equals(url.getHost()) &&
            url.getPort()==-1 && url.getUserInfo()==null &&
            "/games.html".equals(url.getEncodedPath()) &&
            "sudoku".equals(url.getQueryParameter("game"));
    }
    private static void result(WebMessagePort port,int id,JSONObject data,String error) {
        try {
            JSONObject out=new JSONObject().put("type","sudokuResponse").put("id",id);
            if(error!=null||data==null){out.put("error",error!=null?error:"暂时无法连接站内榜。");if("登录后才可提交站内成绩。".equals(error))out.put("http",401);}
            else out.put("data",data);
            port.postMessage(new WebMessage(out.toString()));
        } catch(Exception ignored) { /* Old page's port has been closed. */ }
    }
    static boolean intercept(MainActivity host,WebView view,WebMessagePort port,String raw) {
        if(raw==null||!raw.startsWith("{\"op\":\"sudokuRequest\","))return false;
        if(port==null||raw.length()>2400||!sudokuPage(view))return true;
        int id=-1;
        try {
            JSONObject input=new JSONObject(raw);
            id=input.optInt("id",-1);
            if(id<1)return true;
            final Api api=host.api;
            if(!api.signedIn()){result(port,id,null,"登录后才可提交站内成绩。");return true;}
            final String account=api.username();
            final String action=input.optString("action");
            JSONObject body=new JSONObject().put("action",action).put("game","sudoku");
            if("start".equals(action)) {
                String diff=input.optString("difficulty");
                if(!"easy".equals(diff)&&!"medium".equals(diff)&&!"hard".equals(diff))
                    {result(port,id,null,"无效的数独难度。");return true;}
                body.put("difficulty",diff);
            } else if("submit".equals(action)) {
                String ticket=input.optString("ticket"),board=input.optString("board");
                if(!ticket.matches(TOKEN)||!board.matches("[1-9]{81}"))
                    {result(port,id,null,"本局校验失败，请重新开始。");return true;}
                body.put("ticket",ticket).put("board",board);
            } else {result(port,id,null,"不支持的数独操作。");return true;}
            final int requestId=id;
            api.post(ENDPOINT,body,(data,error)->{
                try {
                    if(sudokuPage(view)&&api.signedIn()&&account.equals(api.username()))
                        result(port,requestId,data,error);
                } catch(RuntimeException ignored) { /* Navigation race. */ }
            });
        } catch(Exception ignored) {
            if(id>0)result(port,id,null,"无法发起数独排名请求。");
        }
        return true;
    }
}
