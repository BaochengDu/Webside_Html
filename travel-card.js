export const uuid=s=>typeof s==='string'&&/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(s);
export const tripMarker=s=>typeof s==='string'?/^\[\[trip:([a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12})\]\]$/i.exec(s)?.[1]?.toLowerCase():null;
const icons={
 trip:'M8 7V5a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2m5 3v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-8a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2zM8 8v12m8-12v12',
 share:'M7 12a2 2 0 1 0-4 0 2 2 0 0 0 4 0zm14-7a2 2 0 1 0-4 0 2 2 0 0 0 4 0zm0 14a2 2 0 1 0-4 0 2 2 0 0 0 4 0zM7 11l10-5M7 13l10 5',
 pin:'M12 21s6-5.6 6-11a6 6 0 1 0-12 0c0 5.4 6 11 6 11zm2-11a2 2 0 1 1-4 0 2 2 0 0 1 4 0z',
 chat:'M21 11c0 4-3.8 7-8.5 7H9l-4 3v-5c-1.4-1.3-2-3-2-5 0-4.1 4-7 9-7s9 2.9 9 7z',
 code:'M3 3h7v7H3zm11 0h7v7h-7zM3 14h7v7H3zm11 0h3v3h-3zm4 4h3v3h-3z',
 plus:'M12 5v14M5 12h14'};
export function icon(name){
 const ns='http://www.w3.org/2000/svg',svg=document.createElementNS(ns,'svg'),p=document.createElementNS(ns,'path');
 svg.setAttribute('viewBox','0 0 24 24');svg.setAttribute('class','ico');svg.setAttribute('aria-hidden','true');
 svg.setAttribute('fill','none');svg.setAttribute('stroke','currentColor');svg.setAttribute('stroke-width','1.7');svg.setAttribute('stroke-linecap','round');svg.setAttribute('stroke-linejoin','round');
 p.setAttribute('d',icons[name]??icons.trip);svg.append(p);return svg;
}
export function travelCard(id){
 const a=document.createElement('a');a.className='dm-travel-card';a.href='/travel.html?trip='+encodeURIComponent(id);a.target='_blank';a.rel='noopener noreferrer';a.append(icon('trip'),'查看旅行行程 ›');return a;
}
