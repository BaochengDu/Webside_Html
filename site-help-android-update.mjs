// Shared by the website's fallback and the app/website customer-service API.
const FAILED=/(?:失败|不成功|没反应|無反應|没有反应|不弹|没弹|没有安装页|打不开|不出来|没出来|无法|不能|不行|不了|更新不上|更新不动|安装不上)/u;
const UPDATE=/(?:安装更新|更新已下载|版本更新|应用内更新|软件内更新|内置更新|覆盖安装|(?:App|潼\s*Chat|安卓|小米|软件|应用).{0,10}(?:更新|升级)|(?:更新|升级).{0,12}(?:安装页|安卓|小米|安装确认))/iu;
const PERMISSION=/(?:安装未知应用|允许来自此来源|此来源的应用|未知来源.*安装|安装权限)/u;
const INSTALL=/(?:安装更新|打开安装|安装窗|安装页|安装确认|更新已下载|安装包已下载|下载好了|下载完成|下载完了|校验通过|已核验)/u;
const DOWNLOAD_ONLY=/(?:下载失败|下载不了|无法下载|不能下载|下载中断|下载没完成|校验失败)/u;

export function answerAndroidUpdate(question) {
  if(typeof question!=='string'||(!UPDATE.test(question)&&!(PERMISSION.test(question)&&/(?:潼\s*Chat|更新|升级)/iu.test(question))))return null;
  if(DOWNLOAD_ONLY.test(question)&&!INSTALL.test(question))return null;
  if(!FAILED.test(question)&&!PERMISSION.test(question))return null;
  return '如果潼Chat已下载更新，但点「安装更新」没有安装页：在手机系统设置里搜索「安装未知应用」，选「潼Chat」，打开「允许来自此来源」。回到「我 → 设置 → 关于潼Chat → 版本更新」，再点安装并在安卓窗口确认。只需授权潼Chat，不用关闭全局安全保护或卸载旧版。若已授权仍不行，请告诉我机型和提示。';
}
