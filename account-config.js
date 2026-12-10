// Only the publishable key ever reaches the browser. Keep privileged keys on the server.
const response=await fetch('/api/account-config',{cache:'no-store'});
const publicConfig=response.ok?await response.json():null;
export const HOST=publicConfig?.host||'', KEY=publicConfig?.key||'';
