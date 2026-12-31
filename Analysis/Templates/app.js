'use strict';
const $=q=>document.querySelector(q),D=JSON.parse($('#data').textContent),C=D.config,R=D.runs,base=R[0],colors=['#007e76','#d47428','#376aaa','#9e5285','#637984','#b7a341'];
const units=Object.fromEntries(Object.entries(JSON.parse(D.units)).flatMap(([unit,keys])=>keys.split(' ').map(key=>[key,unit])));
const esc=x=>String(x??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const num=(x,d=2)=>Number.isFinite(x)?(Math.abs(x)<.5*10**-d?0:x).toLocaleString('en-US',{maximumFractionDigits:d,minimumFractionDigits:d}):'—';
const fmt=x=>typeof x==='number'?num(x,Math.abs(x)<.1?4:2):esc(x??'—'),unpack=(a,n)=>Array.from({length:a.length/n},(_,i)=>Array.from({length:n},(_,j)=>a[i+j*a.length/n]));
const table=(cols,rows,cls='')=>`<div class="scroll"><table class="${cls}"><thead><tr>${cols.map(c=>`<th>${esc(c)}</th>`).join('')}</tr></thead><tbody>${rows.map(row=>`<tr>${row.map(v=>`<td>${fmt(v)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
const box=(title,b)=>`<div class="box"><h3>${title}</h3>${b}</div>`, grid=(...b)=>'<div class="grid">'+b.join('')+'</div>',note=t=>'<p>'+t+'</p>',details=(t,x)=>`<details><summary>${t}</summary>${x}</details>`;
const cards=items=>'<div class="cards">'+items.map(([label,v,u,sub='',d=2])=>`<div class="card"><span>${label}</span><strong>${typeof v==='string'?esc(v):num(v,d)} <em>${u}</em></strong><small>${sub}</small></div>`).join('')+'</div>';
const select=(id,items)=>`<select id="${id}" aria-label="${id}">${items.map((x,i)=>`<option value="${i}">${esc(x)}</option>`).join('')}</select>`;
const bars=(data,u='kWh')=>data.map(([name,v])=>`<div class="bar"><span>${esc(name)}</span><div class="track"><i style="width:${100*Math.abs(v)/Math.max(1e-9,...data.map(x=>Math.abs(x[1])))}%;background:${v<0?'#d5894a':'#12877f'}"></i></div><strong>${num(v,1)} ${u}</strong></div>`).join('');
const tags=['Executive summary','Vehicle configuration','Route & duty cycle','Energy & range','Energy balance','Battery','BMS limits','Motors & inverters','Gears & axle','Road loads','Speed tracking','Vehicle capability','Brake recovery','Auxiliary loads','Event diagnostics','Sensitivity','Run comparison','Recommendations','Data quality','Methods & sources'];
const ids=['Overview','Configuration','Route','Consumption','Energy','Battery','BMS','Drive','Gears','Dynamics','Driver','Performance','Braking','Auxiliary','Diagnostics','Sensitivity','Comparison','Actions','Quality','Appendix'];
const enabled=i=>!D.sections.length||D.sections.includes(ids[i])||[0,18,19].includes(i);
const pad=i=>String(i+1).padStart(2,'0');
let r,k,P,T,charts=[],domain=null,hover=null,selection=0;
const section=(i,x)=>enabled(i)?`<section id="s${i}">${i?`<div class="over">${pad(i)} &nbsp; / &nbsp; EV BUS 2027</div><h2>${tags[i]}</h2>`:''}${x}</section>`:'';
const metrics=(items,obj=k)=>table(['Indicator','Value','Unit'],items.map(([key,name,u])=>[name,obj[key],u]));
const chart=(keys,labels,u,opts={})=>{
 const id=charts.length;charts.push({keys,labels,u, ...opts});
 return `<div class="chart ${opts.size||''}"><div class="legend">${labels.map((l,i)=>`<b style="--c:${colors[i%colors.length]}">${esc(l)}</b>`).join('')}<span>${esc(u)}</span></div><canvas role="img" aria-label="${esc(labels.join(', '))}" id="c${id}"></canvas></div>`
};
function nearest(a,x){let l=0,h=a.length-1;while(l<h){let m=(l+h)>>1;if(a[m]<x)l=m+1;else h=m}return l&&x-a[l-1]<a[l]-x?l-1:l}
function draw(o){
 const el=o.el;if(!el||!el.isConnected||!el.clientWidth)return;
 let W=el.clientWidth,H=el.clientHeight,dpr=Math.min(2,devicePixelRatio||1);
 el.width=W*dpr;el.height=H*dpr;let g=el.getContext('2d');g.scale(dpr,dpr);
 let axis=$('#axis').value,independent=!!o.x||!!o.event,source=o.source||T,xx=o.x||source[o.event?'time':axis],series=o.keys.map(key=>Array.isArray(key)?key:source[key]);
 if(o.peer){let other=o.peer[axis];series[1]=xx.map(x=>x>other.at(-1)?null:o.peer.battery[nearest(other,x)])}
 let [a,b]=o.event||(!independent&&domain)||[xx[0],xx.at(-1)];if(!(b>a))b=a+1;
 let start=Math.max(0,nearest(xx,a)-1),end=Math.min(xx.length-1,nearest(xx,b)+1);
 let lo=Infinity,hi=-Infinity;
 for(let arr of series)for(let i=start;i<=end;i++)if(Number.isFinite(arr[i])){lo=Math.min(lo,arr[i]);hi=Math.max(hi,arr[i])}
 if(!isFinite(lo)){g.fillText('No valid samples in this interval',12,35);return}
 if(hi===lo){hi+=1;lo-=1}
 const margin=(hi-lo)*.07;lo-=margin;hi+=margin;
 const L=55,A=14,B=H-27,Z=W-14,X=x=>L+(x-a)/(b-a)*(Z-L),Y=y=>A+(hi-y)/(hi-lo)*(B-A);
 o.at=x=>a+Math.max(0,Math.min(1,(x-L)/(Z-L)))*(b-a);
 g.font='11px Segoe UI, Arial';g.fillStyle='#577284';g.textAlign='right';
 for(let i=0;i<5;i++){const value=lo+(hi-lo)*i/4,y=Y(value);g.fillText(num(value,hi-lo<1?3:hi-lo<12?1:0),L-7,y+4);g.strokeStyle='#dfe8ed';g.beginPath();g.moveTo(L,y);g.lineTo(Z,y);g.stroke()}
 let ticks=Math.max(2,Math.floor((W-85)/100)),scale=(!independent&&axis==='time'&&b-a>=300)?60:1;
 for(let i=0;i<=ticks;i++){let v=a+(b-a)*i/ticks;g.textAlign=i===ticks?'right':i?'center':'left';g.fillText(num(v/scale,(b-a)/scale<20?2:1)+(i===ticks?' '+(o.xunit|| (o.event?'s':axis==='km'?'km':scale===60?'min':'s')):''),X(v),H-6)}
 g.save();g.beginPath();g.rect(L,A,Z-L,B-A);g.clip();
 if(o.points){g.fillStyle='#5389ad44';o.points[0].forEach((x,i)=>g.fillRect(X(x)-1.5,Y(o.points[1][i])-1.5,3,3))}
 series.forEach((arr,j)=>{g.strokeStyle=colors[j%colors.length];g.fillStyle=g.strokeStyle;g.lineWidth=j===0?1.7:1.3;g.setLineDash(j===1&&o.dash?[6,4]:[]);g.beginPath();let on=false;
 for(let i=start;i<=end;i++){if(!Number.isFinite(arr[i])){on=false;continue}let x=X(xx[i]),y=Y(arr[i]);if(o.scatter)g.fillRect(x-1,y-1,2,2);else if(on)g.lineTo(x,y);else{g.moveTo(x,y);on=true}}
 g.stroke()});g.setLineDash([]);
 if(o.focus!=null){g.fillStyle='#e88e3540';g.fillRect(X(o.focus[0]),A,Math.max(2,X(o.focus[1])-X(o.focus[0])),B-A)}
 if(hover&&hover.group===(o.x?el.id:o.event?'event':'route')&&hover.x>=a&&hover.x<=b){let x=X(hover.x);g.strokeStyle='#566c7c';g.beginPath();g.moveTo(x,A);g.lineTo(x,B);g.stroke()}
 g.restore();o.values=x=>{let i=nearest(xx,x);return `<b>${num(xx[i],2)} ${o.xunit||(o.event||axis==='time'?'s':'km')}</b>`+series.map((s,j)=>'<br>'+esc(o.labels[j])+' · '+num(s[i],3)+' '+esc(o.u)).join('')};
}
function redraw(){for(let o of charts)if(o.el&&o.el.isConnected)draw(o)}
function link(){
 charts.forEach((o,i)=>{
 const el=$('#c'+i);if(!el||el===o.el)return;o.el=el;draw(o);
 let from=null;const tip=$('#tip');
 el.onpointerdown=e=>{if(!o.x&&!o.event&&o.at){from=o.at(e.offsetX);el.setPointerCapture(e.pointerId)}};
 el.onpointerup=e=>{if(from!=null){let to=o.at(e.offsetX);if(Math.abs(to-from)>.001){domain=[Math.min(from,to),Math.max(from,to)];redraw()}from=null}};
 el.ondblclick=()=>{domain=null;redraw()};
 el.onpointermove=e=>{if(!o.at||!o.values)return;let x=o.at(e.offsetX);hover={group:o.x?el.id:o.event?'event':'route',x};tip.innerHTML=o.values(x);tip.style.display='block';tip.style.left=Math.max(5,Math.min(innerWidth-tip.offsetWidth-8,e.clientX+16))+'px';tip.style.top=Math.max(0,Math.min(innerHeight-tip.offsetHeight-8,e.clientY+14))+'px';for(let p of charts){if(p.el&&p.el.isConnected){let q=p.el.getBoundingClientRect();if(q.bottom>0&&q.top<innerHeight)draw(p)}}};
 el.onpointerleave=()=>{hover=null;tip.style.display='none';redraw()};
 });
}
function bus(){return `<svg class="bus" viewBox="0 0 420 175" aria-label="Electric bus side elevation"><defs><pattern id="dots" width="14" height="14" patternUnits="userSpaceOnUse"><circle cx="1" cy="1" r="0.8" fill="#7fa7b6"/></pattern></defs><rect width="420" height="175" fill="url(#dots)" opacity=".45"/><g stroke="#8db9cb" fill="none"><path d="M12 142H408 M30 151v13m353-13v13M30 158H383M30 20v15m353-15v15M30 27H383"/><path d="M30 27l9-3v6zM383 27l-9-3v6z"/></g><g stroke="#cef5fc" stroke-width="1.7" fill="#173f58"><path d="M30 129V54q0-9 9-9h316q14 0 18 14l10 39v31Z"/><path d="M68 45v-9h168l20 9M273 45v-6h54v6"/><path d="M37 55h287v40H37zM332 55h29l12 40h-41z" fill="#0b2538"/><path d="M80 55v40m45-40v40m44-40v40m43-40v40m37-40v40m39-40v40M35 117h343"/><path d="M36 105H327l17 10" stroke="#55dac8" stroke-width="4"/><path d="M154 55h40v72h-40zM329 55h29v72h-29z" fill="#102e42"/><path d="M174 55v72m170-72v72"/></g>${[92,292].map(x=>`<circle cx="${x}" cy="124" r="19" stroke="#def3f5" stroke-width="2" fill="#0b2538"/><circle cx="${x}" cy="124" r="8" stroke="#67cabb" stroke-width="2" fill="none"/>`).join('')}<path fill="#61e1c9" d="M233 109l-9 10h7l-3 8 11-12h-7z"/></svg>
`}
const ruleNames={consumption:'Energy · kWh/100 km',rmse:'Tracking · km/h',temperature:'Peak average cell temperature · °C',capture:'Braking capture · %',currentUtil:'BMS utilization · %',efficiency:'Battery to wheel · %',jerk:'Jerk RMS · m/s³',shiftsPerKm:'Shifts / km'};
const tests=()=>[
 ['Pack capacity difference',r.overview.capacityError,0,'Ah'],['Terminal energy closure',k.balancePct,C.balanceTolerancePct,'% draw'],
 ['DC link',k.dcResidual,C.powerResidualKW,'kW'],['Motor + inverter',k.driveResidual,C.powerResidualKW,'kW'],['Gearbox map',k.gearMapError,0.000001,'kW'],['Gearbox power',k.gearResidual,C.powerResidualKW,'kW'],['Gearbox speed × ratio',k.gearSpeedError,0.00001,'rad/s'],['Final drive',k.axleResidual,C.powerResidualKW,'kW'],
 ['Longitudinal force in motion',k.forceResidual,1,'N'],['Brake blending',k.brakeMismatch,1,'N'],['Request clamp',k.controlError,.001,'Nm'],['Gear / ratio mismatches',k.badRatio+k.gearError,0,'samples'],
 ['Motor limit violation',k.torqueViolation,.001,'Nm'],['Current beyond BMS',k.currentViolation,.001,'A'],['SOC out of bounds',k.badSOC,0,'samples'],['Nonpositive voltage',k.badVoltage,0,'samples'],['Drive and battery signal checks',k.aliasError,.00001,'max Δ'],['Logging interval error',k.timeError,.00001,'s'],P.distanceMode?['Unfinished route',r.route.completed?0:1,0,'flag']:['Route end mismatch',Math.abs(k.routeGap),k.step+.00001,'s'],['Target replay',k.sourceMismatch,.01,'km/h'],['Map bounds',k.clipped,0,'map-samples'],['Distance shortfall',Math.max(0,100-k.completion),1,'%']];
const categories=()=>[['Rolling resistance',k.rolling],['Air drag',k.drag],['Auxiliaries',k.aux],['Motors',k.motor],['Inverters',k.inverter],...(r.overview.hasCable?[['Drive cables',k.cable]]:[]),['Gearbox',k.gearLoss],['Final drive',k.axle],['Brake resistor',k.resistor],['Friction brakes',k.friction],['Grade work',k.climb],['Kinetic change',k.kinetic]];
const ranked=()=>categories().filter(x=>x[1]>0).sort((a,b)=>b[1]-a[1]);
const scenarios=()=>unpack(r.sensitivity,6).sort((a,b)=>b[2]-a[2]);
const fatal=()=>tests().filter(t=>t[1]!=null&&t[1]>t[2]);
function overview(){
const top=ranked()[0]||['Unresolved',0],best=scenarios()[0],bad=fatal();
const partial=bad.length?`<div class="call warn">${bad.length} checks need review. ${bad.map(b=>b[0]).join(' · ')}. Resolve before sign-off.</div>`:'';
const hero=`<div class="hero">${bus()}<div><div class="over">EV BUS 2027 &nbsp; / &nbsp; Energy & performance review</div><h1>${esc(r.route.name.replace(' to ',' → '))}</h1><p>${esc(r.stopReview.mode)} &nbsp; · &nbsp; ${esc(r.route.kind)} &nbsp; · &nbsp; ${num(k.km,1)} km &nbsp; · &nbsp; ${num(k.duration/60,1)} min</p><small>${num(P.global.mec_massVehicle_kg/1000,1)} t &nbsp; / &nbsp; ${P.phys.eess.HVBA_n} parallel packs &nbsp; / &nbsp; 2 × ${P.driveKW} kW &nbsp; / &nbsp; ${num(k.ambientMin,1)} to ${num(k.ambientMax,1)} °C</small><div class="file">${esc(r.file)} &nbsp; · &nbsp; ${D.generated}</div></div></div>`;
const findings=[
 ['Where the energy went',`${top[0]} accounted for ${num(top[1],2)} kWh. Rolling and aerodynamic work together were ${num(k.rolling+k.drag)} kWh. The net climb contributed ${num(k.climb)} kWh.`],
 ['Tracking under load',`The bus covered ${num(k.completion,3)}% of scheduled distance. It lagged by more than ${C.speedTolerance} km/h for ${num(k.deficitTime,1)} s. Requested traction exceeded the available torque during ${num(k.deficitClip,1)} s of that deficit.`],
 ['Battery headroom',`Peak utilization reached ${num(k.currentUtil,1)}% of the signed current limit. ${k.electricClip>0?'The CPC electrical budget clipped demand for '+num(k.electricClip,1)+' s.':'No electrical budget clipping was identified at logged requests.'}`],
 ['Braking recovery',`Of ${num(k.braking)} kWh at the wheels, ${num(k.returned)} kWh reached the battery and ${num(k.auxRecovered)} kWh supplied auxiliaries directly. The brake resistor dissipated ${num(k.resistor)} kWh. Friction dissipated ${num(k.friction)} kWh.`],
 ['First design check',`${best[2]>0?esc(best[0])+' has the largest screened change at '+num(best[2])+' kWh ('+best[1]+'). Confirm on an identical route with matched SOC.':'No positive opportunity was quantified.'}`]];
return hero+partial+targetSummary(k)+cards([['Net consumption',k.consumption,'kWh/100 km',num(k.mileage)+' km/kWh'],['Terminal energy',k.net,'kWh',num(k.draw,1)+' drawn · '+num(k.returned,1)+' returned'],['Final charge',k.endSOC,'%',num(k.startSOC,1)+'% at departure'],['Speed error',k.rmse,'km/h','RMS · '+num(k.distanceError,1)+' m distance gap',3]])+
`<div class="split">${box('Engineering judgement',`<p class="lead"><b>The largest energy demand came from ${top[0].toLowerCase()} (${num(top[1])} kWh).</b> ${findings[4][1]}</p>${note(findings[1][1])}<a href="#s18">${bad.length?'Review flagged checks':'Review energy closure'} ↗</a>`)}${box('Largest positive energy terms',bars(ranked().slice(0,5))+'<small>Net terminal boundary · signed offsets in the energy ledger</small>')}</div>`+
box('Run overview',table(['Measure','Selected run','Context'],unpack(r.overview.rows,3),'left'))+
box('Trip profile',chart(['speed','target'],['Actual','Target'],'km/h',{dash:true,size:'small'})+chart(['battery'],['Battery discharge (+) / charging (−)'],'kW',{size:'small'})+'<small>Drag across a time series to zoom linked charts. Hover for sample values. Double-click to reset.</small>')+
cards([['Average speed',k.avg,'km/h',num(k.peak,1)+' km/h peak',1],['Range estimate',k.range,'km',C.socFloor+'–'+C.socCeiling+'% SOC · repeated duty',0],['Braking capture',k.capture,'%',num(k.returned)+' kWh to battery',1],['Drive losses',k.losses,'kWh','Motors, inverters, cables, gearbox and axle']])+
grid(box('Five review points',findings.map(([a,b],i)=>`<div class="action"><b>0${i+1} &nbsp; ${a}</b><p>${b}</p></div>`).join('')),box('Engineering targets',targetPanel(k)+
metrics([['maxDraw','Peak discharge','A'],['temperature','Peak temperature','°C'],['maxDrive','Peak traction','kW'],['maxRecovery','Peak regeneration','kW'],['shifts','Gear shifts','count'],['heat','Battery heat','kWh'],['aux','Auxiliary load','kWh']])))}
function config(){
let b=P.phys.eess;return cards([['Mass',P.global.mec_massVehicle_kg,'kg','As simulated',0],['Usable charge',k.ah,'Ah',b.HVBA_n+' packs · '+b.bat_soh+'% SOH',0],['Motor rating',2*P.driveKW,'kW','Combined mechanical cap',0],['Final drive',P.global.mec_iDiffAxle,': 1','Ratio',3]])+
grid(box('Chassis and road loads',table(['Quantity','Value'],[['Wheel radius (m)',P.global.mec_rWheelDriven/1000],['Rolling coefficient',P.phys.mec.mec_fRollCoeffOverall],['Drag area (m²)',P.phys.mec.aero.aeroCdA_m2],['Air density (kg/m³)',P.rho],['Gravity (m/s²)',P.g],['Brake capacity (N)',P.brake],['Gear ratios',P.ctrl.cpc.dep.iT.join(' / ')]])),
box('Controls and energy storage',table(['Quantity','Value'],[['PI gains and integral bound',[P.kp,P.ki,P.iMax].join(' / ')],['Upshifts (km/h)',P.shift1+' / '+P.shift2],['Load on / off',P.loadOn+' / '+P.loadOff],['Shift guard (rpm)',P.shiftRPM],['Cell capacity per pack (Ah)',P.ctrl.bms.BMS_EOL_LimCellCpAh],['Initial temperature (°C)',b.Temp_init],['Heat capacity / cooling',P.heatCap+' J/K · '+P.cool+' W/K'],['Step / log interval',P.dt+' s / '+P.logDt+' s']])))+
details('All stored settings and calibration arrays',`<pre>${esc(JSON.stringify(P,null,2))}</pre>`)+note('Source: saved sMP. Loss, OCV, resistance and current maps are treated as assumptions unless supported by separate validation evidence. No model revision was recorded.')}
function routeMap(){
const a=r.route.geo;if(!a?.length)return note('No matching geographic coordinates. Use the distance trace.');
const pts=a.map(p=>[p[2]*Math.cos(a[0][1]*Math.PI/180),-p[1]]),x=pts.map(p=>p[0]),y=pts.map(p=>p[1]),w=Math.max(...x)-Math.min(...x),h=Math.max(...y)-Math.min(...y),q=Math.min(344/(w||1),206/(h||1)),xmin=Math.min(...x),ymin=Math.min(...y);
const xy=pts.map(p=>[200+(p[0]-xmin-w/2)*q,126+(p[1]-ymin-h/2)*q]);
return `<svg viewBox="0 0 400 255" class="route"><defs><pattern id="grid" width="24" height="24" patternUnits="userSpaceOnUse"><path d="M0 24V0H24" fill="none" stroke="#dae6e9"/></pattern></defs><rect width="400" height="255" fill="#f4f9fa"/><rect width="400" height="255" fill="url(#grid)"/><polyline fill="none" stroke="#007b72" stroke-linejoin="round" stroke-width="3" points="${xy.map(p=>p.map(x=>x.toFixed(1)).join(',')).join(' ')}"/>${[0,xy.length-1].map((j,i)=>`<circle cx="${xy[j][0]}" cy="${xy[j][1]}" r="6" stroke="white" stroke-width="2" fill="${i?'#ce6b25':'#103452'}"/><text x="${xy[j][0]+10}" y="${xy[j][1]-7}" font-size="12">${i?'B':'A'}</text>`).join('')}<text x="12" y="21" font-size="12">↑ N</text></svg><small>A · ${a[0].slice(1,3).map(x=>num(x,4)).join(', ')} &nbsp; B · ${a.at(-1).slice(1,3).map(x=>num(x,4)).join(', ')}</small>`}
const binTable=b=>table(['Band','s','km','Net kWh','kWh/100 km','Loss¹','Service','Grade','Aux'],b.labels.map((label,j)=>[label,...b.values[j]]).filter(row=>row[1]>0));
function stopComparison(){
 const s=r.stopReview,rows=unpack(s.rows,s.columns.length);
 if(!rows.length)return box('Stop comparison',note('No stops scheduled for this route.'));
 const peak=i=>rows.reduce((m,row)=>Number.isFinite(row[i])?Math.max(m,Math.abs(row[i])):m,0);
 const summary=s.observed+' of '+s.planned+' planned stops observed.'+(s.observed?' Largest absolute errors were '+num(peak(3),3)+' m in position and '+num(peak(6),3)+' s in duration.':'');
 const body=rows.map(row=>row.map((v,i)=>i===0||i===s.columns.length-1?v:num(v,3)));
 return box('Stop comparison · '+esc(s.mode),note(summary)+table(s.columns,body)+note(s.note));
}
function route(){
const g=r.route.geo;
return grid(box('Scheduled road geometry',routeMap()),box('Duty summary',metrics([['targetKm','Scheduled','km'],['km','Actual','km'],['moving','Moving','s'],['stopped','Stationary','s'],['movingSpeed','Moving mean','km/h'],['stops','Stops incl. terminals','count'],['stopDuration','Mean stop','s'],['stopsPerKm','Stop frequency','/km'],['up','Cumulative rise','m'],['down','Cumulative descent','m'],['ascentPerKm','Ascent intensity','m/km']])))+
note(esc(r.route.source))+stopComparison()+
box('Terrain and operating conditions',(g?.length?chart([g.map(x=>x[3])],['Scheduled terrain'],'m',{x:g.map(x=>x[0]),xunit:'km',size:'small'}):'')+chart(['grade'],['Applied grade'],'%',{size:'small'})+chart(['ambient'],['Ambient'],'°C',{size:'small'})+note(P.distanceMode?'Distance mode. Requested speed, grade and ambient temperature follow actual vehicle position. Dwell starts at standstill. Elapsed time differs from plan by '+num(-k.routeGap,1)+' s.':'Time mode. Requested speed, grade and ambient temperature follow scheduled time. Grade work uses actual wheel travel.'))+
box('Operating distribution',select('bins',Object.keys(r.bins))+'<div id="distribution"></div>'+note('¹ Loss combines motor, inverter, gearbox, axle and battery heat in kWh. Service, grade and auxiliary terms are also kWh. Overlapping conditions are shown in separate breakdowns.'))+
box('Highest net energy segments',table(['Start km','Length km','Net kWh','Grade kWh','Aux kWh','Service kWh'],r.segments.values.map((a,i)=>[i*C.segmentKm,a[1],a[2],a[6],a[7],a[5]]).sort((a,b)=>b[2]-a[2]).slice(0,8))+note('Logged intervals are assigned to their starting bin. Short final segments may have different lengths.'))+details('All distance segments',binTable(r.segments))}
function economy(){return cards([['Terminal intensity',k.perKm,'kWh/km','Actual travel',3],['Electric mileage',k.mileage,'km/kWh','Net energy'],['Specific consumption',k.whkm,'Wh/km','Terminal'],['Mass intensity',k.tonneKm,'Wh/t·km','Total vehicle mass']])+
grid(box('Net energy and storage',metrics([['draw','Gross discharge','kWh'],['returned','Gross charge','kWh'],['net','Net discharge','kWh'],['heat','Pack losses','kWh'],['stored','Approx. stored depletion','kWh'],['throughput','Terminal throughput','kWh'],['passengerKm','Passenger intensity','Wh/pkm']])),box('Range under repeated duty',metrics([['energyWindow','Usable window','kWh'],['range','Window range','km'],['energyRemaining','Energy above floor at arrival','kWh'],['remaining','Additional range','km']])+note(`Discharge OCV integrated between ${C.socFloor}% and ${C.socCeiling}% at initial pack temperature. Remaining energy uses arrival temperature and SOC. The same net stored energy rate is assumed. No aging or weather forecast.`)))+box('Energy accumulation',chart(['net'],['Net terminal draw'],'kWh'))+note('Charging equipment is outside the model. Grid energy and grid efficiency are unavailable. Passenger intensity requires an occupancy input.')}
function sankey(title,total,items){
 const sum=items.reduce((s,x)=>s+x[1],0);if(!(sum>0))return note('No positive flow.')
 let y=32;const h=185,gap=9,H=h+gap*(items.length-1)+70,shift=(items.length-1)*gap/2;
 return `<svg class="flow" viewBox="0 0 800 ${H}" role="img" aria-label="${title}"><g font-family="Segoe UI" font-size="14" fill="#15364d"><text x="12" y="${H/2-10}" font-weight="bold">${title}</text><text x="12" y="${H/2+14}">${num(total)} kWh</text><rect x="177" y="${32+shift}" width="9" height="${h}" fill="#12394e"/>${items.map(([name,v],i)=>{let dy=h*v/sum,sy=y+shift-i*gap,c=colors[i%colors.length],target=y;y+=dy+gap;return `<g><title>${name} · ${num(v,3)} kWh · ${num(100*v/sum,1)}%</title><path d="M186 ${sy} C340 ${sy} 380 ${target} 524 ${target}v${dy} C380 ${target+dy} 340 ${sy+dy} 186 ${sy+dy}Z" fill="${c}" opacity=".54"/><rect x="524" y="${target}" width="9" height="${Math.max(.8,dy)}" fill="${c}"/><text x="544" y="${target+dy/2+4}" font-size="12">${name}</text><text x="785" y="${target+dy/2+4}" text-anchor="end" font-size="12" font-weight="bold">${num(v)} kWh</text></g>`}).join('')}</g></svg>`}
function ledger(){const all=categories().concat([['Residual',k.residual]]),positive=all.filter(x=>x[1]>.00001).sort((a,b)=>b[1]-a[1]),total=positive.reduce((s,x)=>s+x[1],0);
return box('Terminal energy waterfall · kWh',waterfall(all))+box('Net demand and signed work',sankey('Positive uses',total,positive)+note(`Positive uses are supplied by ${num(k.net)} kWh of net battery energy plus ${num(total-k.net)} kWh of negative work or balancing offsets. Storage heat (${num(k.heat)} kWh) is upstream. Hover over a ribbon for its share.`))+
box('Where braking energy went',sankey('Wheel braking',k.braking,[['Battery charge',k.returned],['Service brakes',k.friction],['Auxiliary use',k.auxRecovered],['Brake resistor',k.resistor],['Conversion loss',Math.max(0,k.regen-k.elecRecovery)]].filter(a=>a[1]>0))+note('Recovery paths are shown separately and are already reflected in net battery draw.'))+
grid(box('Terminal reconciliation',table(['Term','kWh','Wh/km','Cumulative kWh'],all.map(([l,v],i)=>[l,v,1000*v/k.km,all.slice(0,i+1).reduce((a,b)=>a+b[1],0)]))),box('Closure over time',chart(['residual'],['Unallocated work'],'kWh')+note(`Residual ${num(k.residual,4)} kWh · ${num(k.balancePct,4)}% of gross draw. A finite logger interval and discrete velocity integration can leave small differences. Net grade work replaces gravitational energy change in this sum.`)))}

function mapBox(i,options){
return box('Calibration and operating points',`<div class="toolbar">${select('map'+i,options.map(j=>r.maps[j].name))}${select('mode'+i,['Calibration','Residence (s)','Energy (kWh)',...(i===3?['Drive efficiency (%)']:[])])}${i===5?select('volt'+i,['Gear 1','Gear 2','Gear 3']):i===3?select('volt'+i,r.maps[0].volts.map(v=>v+' V')):''}</div><div id="heat${i}"></div>`)}
function paintMap(i,opts){
 if(!$('#map'+i))return;
 function paint(){
 const j=opts[+$('#map'+i).value],a=r.maps[j],m=+$('#mode'+i).value,z=+($('#volt'+i)?.value||0),pick=v=>Array.isArray(v)?v[z]:v;
 const vals=a[['z','time','energy','z'][m]].map((row,l)=>row.map((v,h)=>{
 if(m!==3)return pick(v);
 let shaft=a.y[l]*a.x[h]*Math.PI/30,dc=shaft+pick(r.maps[0].z[l][h])+pick(r.maps[1].z[l][h]);
 return Math.abs(shaft)<C.minimumPowerKW*1000?null:100*(shaft>0?shaft/dc:dc/shaft)}));
 const high=Math.max(...vals.flat().filter(Number.isFinite)),low=Math.min(...vals.flat().filter(Number.isFinite));
 $('#heat'+i).innerHTML=note(`Rows: ${a.yName} · Columns: ${a.xName} · ${[a.unit,'seconds','kWh','combined conversion %'][m]}. A dot marks an occupied cell.`)+
 `<div class="scroll"><table class="heat"><thead><tr><th>↓ / →</th>${a.x.map(x=>'<th>'+x+'</th>').join('')}</tr></thead><tbody>${vals.map((row,l)=>`<tr><th>${a.y[l]}</th>${row.map((v,h)=>{let q=(v-low)/(high-low||1),t=pick(a.time[l][h]);return `<td title="${a.y[l]} × ${a.x[h]} · ${num(t,1)} s · ${num(pick(a.energy[l][h]),3)} kWh" style="background:rgba(4,116,115,${v==null?0:.055+q*.76});color:${q>.68?'white':'#123142'}">${t>0?'• ':''}${num(v,m===0&&a.unit==='ohm'?4:i===5?(m===2?4:m===0?3:1):m===2?2:1)}</td>`}).join('')}</tr>`).join('')}</tbody></table></div>`+
 note('Nearest calibration points. Energy weights use '+(i===5?'gearbox losses in the selected gear.':j<3?'the selected component across the vehicle.':a.name.includes('limit')?'absolute terminal power.':'system Joule heat.')+' Axis excursions: '+a.clipped+' samples. '+(i===3?'Efficiency is calculated on the calibration grid. Feasibility depends on torque and power limits.':''))
 }
 for(let q of ['map','mode','volt'])if($('#'+q+i))$('#'+q+i).onchange=paint;
 paint()
}
function scatter(x,y,label,u,xunit){let pairs=T[x].map((v,i)=>[v,T[y][i]]).filter(a=>a.every(Number.isFinite)).sort((a,b)=>a[0]-b[0]);return chart([pairs.map(a=>a[1])],[label],u,{scatter:true,x:pairs.map(a=>a[0]),xunit})}
function components(){
let d=P.phys.hvs.drvEmot;
return section(5,cards([['Peak temperature',k.temperature,'°C','Change '+num(k.tempRise)+' °C'],['RMS current',k.rmsCurrent,'A','Peak '+num(k.peakCRate,3)+' C'],['Heat generated',k.heat,'kWh',num(k.peakHeat)+' kW peak'],['Equivalent cycles',k.cycles,'EFC','Throughput basis',3]])+
grid(box('Charge and temperature',chart(['soc'],['Battery SOC'],'%',{size:'small'})+chart(['temp','ambient'],['Battery','Ambient'],'°C',{size:'small'})),
box('Terminal behavior',chart(['voltage','ocv'],['Terminal','Pack OCV'],'V',{size:'small'})+chart(['resistance'],['One pack'],'Ω',{size:'small'})))+
nativePanel('Battery')+grid(box('Electrical utilization',metrics([['minVoltage','Minimum voltage','V'],['maxVoltage','Maximum voltage','V'],['sag','Largest OCV minus terminal','V'],['recovery','Maximum terminal above OCV','V'],['disAh','Discharged','Ah'],['chgAh','Charged','Ah'],['meanCRate','Mean absolute C-rate','C'],['socUse','SOC change used','pp']])),
box('Thermal ledger',chart(['heat','thermalOut'],['Joule heat','Cooling out'],'kW',{size:'small'})+note(`The packs generated ${num(k.heat)} kWh of heat and released ${num(k.thermalOut)} kWh through cooling. The net thermal inventory changed by ${num(k.thermalStored)} kWh. Residual ${num(k.thermalResidual,4)} kWh.`)))+
grid(box('Current versus SOC',scatter('soc','current','Pack system current','A','% SOC')),box('Power versus SOC',scatter('soc','battery','Terminal demand','kW','% SOC')),box('Temperature versus SOC',scatter('soc','temp','Pack temperature','°C','% SOC')),box('Voltage versus current',scatter('current','voltage','Terminal voltage','V','A')))+mapBox(1,[3,4,6,7]))+
section(6,grid(box('Current constraints',chart(['current','charge','discharge'],['Actual','Charge ceiling','Discharge floor'],'A')+chart(['driveMargin','chargeMargin'],['Discharge headroom','Charge headroom'],'A')),box('Available electrical power',chart(['driveKW','chargeKW','battery'],['Discharge limit','Charge magnitude','Terminal draw'],'kW')+metrics([['disPeakUtil','Peak discharge utilization','%'],['chgPeakUtil','Peak charge utilization','%'],['nearDraw','Near discharge limit','s'],['nearCharge','Near charge limit','s'],['lowDriveMargin','Minimum discharge margin','A'],['lowChargeMargin','Minimum charge margin','A'],['electricClip','CPC electrical clipping','s']])))+
note(`Proximity starts at ${num(100*C.nearLimit,1)}% utilization. A current limit can vary with temperature and SOC without reducing requested torque. The CPC also reserves ${num(P.lossReserveW/1000)} kW for traction losses.`)+mapBox(2,[5,8]))+
section(7,cards([['Mechanical drive',k.mechanical,'kWh','Both shafts'],['Electrical draw',k.electrical,'kWh','Positive DC demand'],['Drive conversion',k.driveEff,'%','Forward energy ratio'],['Recovery conversion',k.recoveryEff,'%','Shaft to DC']])+
(r.overview.hasCable?box('Drive cable heat',chart(['cable'],['Cable heat'],'kW',{size:'small'})+note(num(k.cable,4)+' kWh dissipated across both drive paths. Cable heat increases battery draw during traction and reduces energy available for recovery.')):'')+
nativePanel('Drive')+box('Per-unit conversion',table(['Unit','Peak Nm','Min Nm','RMS Nm','Peak kW','RMS kW','Motor kWh loss','Inv. kWh loss','Motor +%','Inv. +%','Motor −%','Inv. −%'],r.parts.map((row,i)=>['Drive '+(i+1),...row]))+note(`Positive and negative columns use energy ratios in traction and regeneration above ${C.minimumPowerKW} kW per shaft. Both motors split torque equally.`))+
grid(box('Torque envelope per motor',chart([d.emot_trqMaxRow,d.emot_trqMinRow],['Traction','Recovery'],'Nm',{x:d.emot_nTab_1stD,xunit:'rpm',points:[T.rpm,T.torque.map(x=>x/2)]})),box('Conversion losses',chart(['motor','inverter'],['Motor pair','Inverter pair'],'kW')))+
grid(box('Operating limits',metrics([['maxRPM','Peak shaft speed','rpm'],['peakTorqueUse','Peak torque utilization','%'],['peakPowerUse','Peak power utilization','%'],['tractionSeconds','In traction','s'],['regenSeconds','In recovery','s'],['constantPower','At rated drive power','s'],['constantTorque','At peak torque','s'],['lowEfficiency','Below '+C.lowEfficiencyPct+'% conversion','s']])),box('Drive conversion',chart(['eta'],['Instantaneous efficiency'],'%')+note('Gaps exclude near-zero power. High losses may come from high demand or prolonged operation. Compare residence and energy at the same voltage.')))+mapBox(3,[0,1]))+
section(8,cards([['Upshifts',k.upshifts,'','Detected transitions',0],['Downshifts',k.downshifts,'','Detected transitions',0],['Rapid reversals',k.hunts,'','Within '+C.gearHuntSeconds+' s',0],['Axle conversion',k.axleEff,'%','Wheel / gearbox output energy']])+
gearboxReview()+grid(box('Gearbox output speed',chart(['gearOmega'],['Output angular speed'],'rad/s')+note('Peak '+num(k.gearPeak)+' rad/s. Motor speed equals gearbox output speed times the selected ratio.')),box('Gearbox power loss',chart(['gearLoss'],['Gearbox loss'],'kW')+note(num(k.gearLoss,4)+' kWh in the gearbox and '+num(k.axle,4)+' kWh in the final drive. See Data quality for any assumed values.')))+box('Transmission duty',chart(['gear','bestGear'],['Selected gear','Lowest loss screened gear'],'gear',{size:'small'})+binTable(r.bins.gear)+note('The grade column reveals route demand within each gear. High consumption in a climbing gear does not establish a ratio problem.'))+
grid(box('Final drive',chart(['gearbox','outTorque','lossNm'],['Axle input','Axle output','Output loss'],'Nm')+chart(['outRPM'],['Axle output speed'],'rpm',{size:'small'})),
box('Adjacent gear screen',chart(['alternative'],['Instantaneous loss difference'],'kW')+note(`An idealized selector could reduce mapped losses by ${num(k.alternative)} kWh across eligible samples. The calculation includes the candidate gear loss and holds axle input torque and speed fixed and checks the motor envelope, shift RPM guard and battery power budget. It omits shift delay, hysteresis, controller reserves and transient costs. Validate with a control rerun.`)))+
details('Gear changes with before / after torque and speed',table(['s','km','From','To','km/h','rpm before','rpm after','Nm before','Nm after','Reserve Nm'],matrix(r.shifts)))+mapBox(4,[2]))+
section(9,grid(box('Wheel force balance',chart(['wheelN','required','available'],['Wheel force','Reconstructed demand','Available'],'N',{dash:true})),box('Road load components',chart(['gradeN','rollN','airN','inertia','serviceN'],['Grade','Rolling','Drag','Inertia','Service'],'N')))+
grid(box('Ascent and descent',metrics([['climbing','Climbing work','kWh'],['descending','Descent work released','kWh'],['gradeMax','Maximum uphill','%'],['gradeMin','Maximum downhill','%'],['gradeUpTime','Uphill above 1%','s'],['gradeDownTime','Downhill below −1%','s'],['minForceReserve','Min. traction reserve','N']])),box('Stored and dissipated energy',chart(['kinetic'],['Kinetic change'],'kWh',{size:'small'})+note(`Rolling demand averaged ${num(k.rollingWh,1)} Wh/km. Air drag averaged ${num(k.airWh,1)} Wh/km. Drag force scales with speed squared and power with speed cubed. Grade and inertial work scale with mass.`))))+
section(10,(T.cruise?box('Cruise control',chart(['cruise'],['Active (1) / inactive (0)'],'1',{size:'small'})+note('Cruise holds the requested speed at section entry. Zero indicates normal driver control.')):'')+box('Speed response',chart(['speed','target'],['Vehicle','Target'],'km/h',{dash:true})+chart(['error'],['Target minus actual'],'km/h',{size:'small'}))+
grid(box('Driver and CPC',chart(['pedal','brake'],['Accelerator','Brake'],'%')+chart(['request','torque','upper','lower'],['Request','Delivered','Upper','Lower'],'Nm',{size:'small'})),
box('Control indicators',metrics([['mae','Mean absolute error','km/h'],['p95','95th percentile |error|','km/h'],['deficit','Largest deficit','km/h'],['overshoot','Largest overspeed','km/h'],['tracking','Within ±'+C.speedTolerance+' km/h','% time'],['fullThrottle','Accelerator ≥99%','s'],['fullBrake','Brake ≥99%','s'],['tracClip','Traction request clipped','s'],['recClip','Regen request clipped','s'],['maxJerk','Peak absolute jerk','m/s³']])+note(`Best whole-trip delay over 0–3 s: ${num(r.lag)} s. A varying reference does not establish step response or settling time. Inspect the linked diagnostic events before retuning the PI controller.`))))+
section(11,grid(box('Delivered acceleration',chart(['accel'],['Acceleration'],'m/s²')+chart(['jerk'],['Jerk'],'m/s³',{size:'small'})),
box('Observed intervals',table(['From km/h','To km/h','Passes','Best s'],r.acceleration)+note('Screened continuous accelerations with no deceleration below −0.2 m/s². Standing starts use a 0.5 km/h crossing. No observation means no qualifying interval. These are not full-load ratings.')))+
grid(box('Theoretical tractive effort',envelope([1,2,3,4],['First','Second','Third','Level road'],'N')),box('Estimated gradeability',envelope([6],['Force surplus / weight'],'%')))+
grid(box('Estimated level acceleration',envelope([5],['Net force / mass'],'m/s²')),box('Observed capability',metrics([['maxAccel','Peak acceleration','m/s²'],['decel','Peak deceleration','m/s²'],['hillSpeed','Mean speed uphill','km/h'],['hillPower','Peak shaft power uphill','kW'],['maxAccelGrade','Highest grade while holding or gaining speed','%'],['zeroSpeedForce','Available at 1 km/h','N']])) )+
note(`Level force margin remains nonnegative through ${k.topEstimate} km/h within the 1–120 km/h grid. The estimate uses motor capability, ratios and axle loss with rolling and air resistance. It ignores battery, adhesion, thermal duration and control restrictions. Confirm with laden launch, hill hold, passing and sustained-speed tests.`)+box('Available reserves',chart(['powerReserve','shaft'],['Additional shaft power','Delivered'],'kW')+chart(['reserve'],['Traction torque headroom'],'Nm',{size:'small'})))+
section(12,cards([['Brake work',k.braking,'kWh','Wheel boundary'],['Regenerative share',k.regenShare,'%','Driveline / braking'],['Battery capture',k.capture,'%','Charge / all braking'],['Recovery path',k.regenEfficiency,'%','Charge / driveline braking']])+
box('Brake resistor',chart(['resistor'],['Dissipated power'],'kW',{size:'small'})+metrics([['resistor','Heat dissipated','kWh'],['peakResistor','Peak power','kW'],['resistorTime','Active time','s']])+note(r.parameters.brcPwrLim==null?'Legacy run without a brake resistor.':'Rated at '+num(r.parameters.brcPwrLim)+' kW. Only generation beyond auxiliary demand and the battery charge limit is dissipated here.'))+
box('Blending and capture',chart(['braking','regen','friction','dcCapture'],['Demand met','Driveline','Service','Recovered DC'],'kW'))+
grid(box('Recovery ledger',metrics([['regen','Wheel to driveline','kWh'],['mechRecovery','Shaft recovery','kWh'],['elecRecovery','Recovered DC','kWh'],['auxRecovered','Direct auxiliary use','kWh'],['returned','Battery charge','kWh'],['maxRegen','Peak charging','kW']])),box('Friction allocation',metrics([['friction','Service brakes','kWh'],['frictionAtLimit','Coincident with clipped request','kWh'],['lowSpeedBrake','Below 5 km/h','kWh'],['brakeScreen','Spare capacity screen','kWh']])+note('The screen integrates the smallest of service power, spare negative torque times shaft speed and charging headroom. It ignores control transients and incremental loss. It is not a promised saving. Overlapping categories must not be summed.'))))+
section(13,grid(box('Auxiliary load',chart(['aux','dcCapture'],['Auxiliaries','Recovered DC'],'kW')+chart(['auxCurrent'],['Auxiliary current'],'A',{size:'small'})),box('Trip burden',metrics([['meanAux','Mean demand','kW'],['peakAux','Peak demand','kW'],['aux','Total','kWh'],['idleAux','Stationary','kWh'],['movingAux','In motion','kWh'],['auxShare','Share of net draw','%'],['auxOpen','Distance burden','kWh/100 km'],['auxRange','Idealized range change at zero load','km']])+note('A constant electrical load consumes energy with elapsed time. Slow trips therefore spend more per kilometre. There are no individually resolved HVAC or accessory channels.'))))}
function matrix(a){return !a.length?[]:Array.isArray(a[0])?a:[a]}
function envelope(cols,names,u){return chart(cols.map(j=>r.envelope.map(a=>a[j])),names,u,{x:r.envelope.map(a=>a[0]),xunit:'km/h'})}

function diagnostics(){
return note(`Events are ranked within each class by peak magnitude × duration. The table includes up to ${Math.floor(C.maxEvents/14)} per class. Counts include all qualifying events. Overlapping episodes share samples.`)+
details('All detected episodes by class',table(['Class','Count','Total s','Longest s'],unpack(r.counts,4)))+
(!r.events.length?note('No events at the selected thresholds.'):`<div class="grid"><div class="box"><h3>Select an episode</h3><div class="scroll"><table><thead><tr><th>Event</th><th>km</th><th>Duration</th><th>Peak</th></tr></thead><tbody>${r.events.map((e,i)=>`<tr id="ev${i}"><td><button data-ev="${i}" class="rowbtn">${pad(i)} · ${esc(e.name)}</button></td><td>${num(e.km,2)}</td><td>${num(e.stop-e.start,1)} s</td><td>${num(e.peak)} ${e.unit}</td></tr>`).join('')}</tbody></table></div></div><div class="box" id="diagnosis"></div></div><div id="window"></div>`)}
function episode(j){
 if(!$('#diagnosis'))return;
 const e=r.events[j],i=nearest(T.time,e.time),x=key=>num(T[key][i],2),bound=e.cause.includes('clipping')?'No torque clamp at peak':e.cause;
 document.querySelectorAll('[id^=ev].selected').forEach(n=>n.classList.remove('selected'));$('#ev'+j).classList.add('selected');
 $('#diagnosis').innerHTML=`<div class="over">Event ${pad(j)} · ${num(e.start,1)}–${num(e.stop,1)} s</div><h3>${esc(e.name)} at ${num(e.km)} km</h3><div class="call">${bound}. ${e.action}</div>`+
 table(['Peak context','Logged values'],[['Speed / target (km/h)',x('speed')+' / '+x('target')],['Grade / gear',x('grade')+'% / '+T.gear[i]],['Grade / inertia force (N)',x('gradeN')+' / '+x('inertia')],['Rolling / drag (N)',x('rollN')+' / '+x('airN')],['Accelerator / brake (%)',x('pedal')+' / '+x('brake')],['SOC / temperature',x('soc')+'% / '+x('temp')+' °C'],['Requested / delivered (Nm)',x('request')+' / '+x('torque')],['CPC range (Nm)',x('lower')+' to '+x('upper')],['Battery kW / current limit use',x('battery')+' / '+x('util')+'%'],['Charge / discharge limits (A)',x('charge')+' / '+x('discharge')],['Net energy / friction (kWh)',num(e.energy,4)+' / '+num(e.friction,4)],['Distance deficit / heat',num(e.gap,2)+' m / '+num(e.heat,4)+' kWh']])+note('High confidence in measured coincidence. Underlying cause requires a controlled rerun. Energy is the interval total, not avoidable energy.');
 const ev={event:[Math.max(0,e.start-C.eventWindowSeconds),Math.min(k.duration,e.stop+C.eventWindowSeconds)],focus:[e.start,e.stop],size:'small'};
 charts=charts.filter(o=>!o.event);
 $('#window').innerHTML=grid(box('Tracking and gradient',chart(['target','speed'],['Target','Vehicle'],'km/h',ev)+chart(['grade','error'],['Grade (%)','Error (km/h)'],'',ev)),box('Torque and electrical demand',chart(['request','torque','upper','lower'],['Request','Actual','Upper','Lower'],'Nm',ev)+chart(['battery','driveKW','friction'],['Terminal','Discharge limit','Service'],'kW',ev)));
 link()
}
function sensitivity(){
 const a=scenarios();
 return box('Isolated first-order opportunities',bars(a.map(x=>[x[0],x[2]])))+
 box('Illustrative changes on the recorded cycle',table(['Change','Basis','Δ kWh saved','Δ kWh/100 km','% of depletion','Δ range km'],a))+
 note('Each row is independent. Positive values denote savings. Mass scales rolling work, grade work and endpoint kinetic change. Drag area and rolling coefficient scale their corresponding road work. Component loss cuts hold the operating points fixed. Auxiliary reductions are capped by the actual load. Range deltas treat a saved kWh at each boundary as a stored kWh. This simplifies conversion losses, braking and controller responses. Do not add these rows or interpret them as simulation results.')}
function flat(obj,path='',out={}){
 for(let [key,v] of Object.entries(obj)){let n=path?path+'.'+key:key;if(v&&typeof v==='object'&&!Array.isArray(v))flat(v,n,out);else out[n]=v}
 return out
}
function differences(u,v){
 let a=flat(u),b=flat(v),str=x=>Array.isArray(x)&&x.flat(3).length>8?'Array · '+x.flat(3).length+' values':JSON.stringify(x);
 return [...new Set([...Object.keys(a),...Object.keys(b)])].filter(k=>k!=='routeFile'&&JSON.stringify(a[k])!==JSON.stringify(b[k])).map(k=>[k,str(a[k]),str(b[k]),Array.isArray(a[k])&&Array.isArray(b[k])?a[k].flat(3).filter((x,i)=>x!==b[k].flat(3)[i]).length+' entries differ':''])
}
function comparison(){
 if(R.length===1)return note('One file selected. Add a second file to compare configurations.');
 const keys=['consumption','net','km','avg','ascentPerKm','startSOC','endSOC','rmse','shifts','capture','currentUtil','temperature','motor','inverter','cable','gearLoss','gearDriveEfficiency','gearRegenEfficiency','axle','aux','heat','rolling','drag','friction','climb'];
 return box('Standstill during scheduled dwell',table(['Run','Mode','Logged dwells','Dwells with motion','Travel during dwell (m)','Net kWh'],R.map((a,i)=>[i+1,a.stopReview.mode,a.stopReview.dwells,a.stopReview.movingDwells,num(a.stopReview.dwellTravel,4),num(a.k.net,4)]))+note('Only samples with s_StopTime above zero are included. Movement during the low-speed approach and departure is excluded.'))+box('Engineering targets by run',table(['Measure','Target',...R.map((_,i)=>'Run '+(i+1))],targetRows(k).map((v,i)=>[v[0],v[2],...R.map(o=>targetRows(o.k)[i][4])]),'targetGrid'))+box('Across the selected simulations',table(['Run','Duty','Mode','km','kWh/100 km','Δ vs ref. %','m rise/km','Aux kWh/100 km','Gearbox kWh','Capture %','RMS km/h'],R.map((a,i)=>[i+1,a.route.name,a.stopReview.mode,a.k.km,a.k.consumption,base.k.consumption?100*(a.k.consumption-base.k.consumption)/Math.abs(base.k.consumption):null,a.k.ascentPerKm,a.k.auxOpen,a.k.gearLoss,a.k.capture,a.k.rmse])))+
 note('Run 1 is the selected reference. Route, configuration and initial state can all change consumption. The comparison reports associations. Δ is candidate minus reference.')+
 R.slice(1).map((o,j)=>{
 let diff=differences(base.parameters,o.parameters),title='Run '+(j+2)+' · '+esc(o.route.name);
 return box(title,`<small>${esc(o.file)}</small><div class="call ${!o.sameRoute||diff.length>1?'warn':''}">${o.sameRoute?'Identical scheduled route':'Different schedules. Compare duty intensity before vehicle design'}. ${diff.length} configuration fields differ.</div>`+
 (o.sameRoute?chart([base.trace.battery,o.trace.battery],['Reference','Run '+(j+2)],'kW',{source:base.trace,peer:o.trace}):'')+
 details('Configuration differences ('+diff.length+')',diff.length?table(['sMP field','Reference','Candidate','Arrays'],diff):'No saved configuration changes.')+
 details('KPI deltas',table(['Metric','Reference','Candidate','Δ','Δ %'],keys.map(key=>{let a=base.k[key],b=o.k[key],delta=a==null||b==null?null:b-a;return [key,a,b,delta,a&&delta!=null?100*delta/Math.abs(a):null]})))+
 details('Operating modes',binTable(o.bins.mode)))
 }).join('')}
function actions(){
 let top=scenarios().filter(x=>x[2]>1e-6).slice(0,5);
 const constraints=[['Drive torque envelope',k.driveOnlyClip],['Drive power ceiling',k.shaftPowerClip],['Recovery torque envelope',k.genOnlyClip],['Recovery power ceiling',k.genPowerClip],['Electrical budget',k.electricClip]].sort((a,b)=>b[1]-a[1]);
 const reason=x=>/Rolling/.test(x)?['Mechanical','Lower tyre hysteresis reduces road work. Check traction and wear.','Laden coastdown and wet grip','Medium']:/mass/.test(x)?['Vehicle','Lower mass reduces grade, inertia and rolling demand. Preserve payload and crash margins.','Repeat at matched passenger load','High']:/Drag/.test(x)?['Body','Lower drag area reduces highway demand. Check cooling airflow and packaging.','Coastdown and constant-speed run','High']:/Aux/.test(x)?['Auxiliaries','Lower continuous demand benefits long dwell periods. Preserve cabin comfort.','Repeat a hot and cold duty cycle','Medium']:/Gear selection/.test(x)?['Control','Changing motor speed changes losses at equal axle demand. Guard against shift cycling.','Repeat with delay and shift penalties','Medium']:['Powertrain','Loss reduction changes cooling demand. Check cost, mass and rating.','Validate a revised component map','High'];
 return grid(box('Where requests were constrained',bars(constraints,'s')+note('Dominant at logged requests: '+(constraints[0][1]>0?constraints[0][0]:'none detected')+'. Duration is not the same as lost performance.')),box('Next decision',note(`${fatal().length?'Resolve '+fatal().length+' flagged checks before accepting the design.':'All available consistency checks passed.'} ${k.deficitTime>0?'Replay the largest speed deficit at matched SOC. Check wheel-force reserve, request saturation and gear feasibility.':'No material underspeed at the configured tolerance. Use a laden climbing test to measure reserve.'}`)+note(`${k.hunts?num(k.hunts,0)+' short shift reversals warrant context checks.':'No short shift reversals were detected.'} ${num(k.frictionAtLimit)} kWh of service braking coincided with lower torque clipping. A separate brake test should isolate speed, SOC and temperature restrictions.`)))+
 box('Five candidate actions',top.map((x,i)=>{let [owner,why,test,cost]=reason(x[0]);return `<div class="action"><span class="pill ${i?'neutral':'warn'}">${i?'P3 · investigate':'P2 · first optimization screen'}</span> &nbsp; <b>${esc(x[0])} · ${num(x[2])} kWh</b> &nbsp; ${owner}${note(why+' '+test+'.')}<small>${cost} implementation complexity (judgement) · Model estimate · ${num(x[5],1)} km indicative range gain · Performance change unverified</small></div>`}).join(''))+
 note('P2 denotes the largest positive isolated screen. P3 identifies subsequent investigation. P1 requires a verified critical issue and is never assigned from a modeled percentile. P4 covers contextual observations. Numerical rankings do not establish business value.')}
function quality(){
return (D.errors.length?'<div class="call bad">Excluded files: '+D.errors.map(esc).join('<br>')+'</div>':'')+
 box('Validation results',table(['Test','Magnitude','Screen','Units','Status'],tests().map(([l,v,lim,u])=>[l,v,lim,u,v==null?'Unavailable':v>lim?'Review':'Within screen'])))+
 note(`${num(k.samples,0)} time stamps · ${num(k.step,4)} s median interval · ${r.fields.length} channels. Finite values, lengths, non-reversing position and chronological order checked before calculation. ${r.notes.map(esc).join(' ')} Alias comparisons apply only when recorded. Map bounds count excursions per map, so a single instant may count more than once.`)+
 box('Limits on interpretation',note('One-dimensional forward vehicle model with a zero-speed clamp. Gear changes are idealized. Gearbox losses use the saved map where available. No shift transients, tire slip, charging infrastructure, individual HVAC loads, aging or regulatory compliance model. Battery voltage uses one delayed current sample. Total heat uses instantaneous current. The stationary force residual can reflect the forward clamp.')+note('Simulated findings are not hardware validation. Slope follows actual position in distance mode and the schedule in time mode. Instantaneous efficiency excludes small shaft powers. Signed energy ratios can be undefined on short net charging trips. The battery OCV integral depends on the chosen discharge curve.'))}
function methods(){return box('Reproduction record',table(['Property','Source'],[['Result',r.file],['Generated',D.generated],['Software','EV Bus Analysis '+D.version+' · MATLAB '+D.matlab],['Model revision','Unavailable in MAT file'],['Route',r.route.source],['Simulated date','No verified acquisition time. Filename retained.'],['Inputs','Saved logout and sMP. Excel supplies the current signal names, units and descriptions.']],'left'))+
 details('Equations, units and assumptions',table(['KPI family','Derivation and boundary'],D.methods||[],'left'))+
 details('All computed indicators',table(['Key','Value','Unit'],Object.entries(k).map(([key,v])=>[key,v,units[key]])))+
 details('Current workbook signal catalogue',table(['Name','Expression','Unit','Description','Range'],unpack(D.dictionary,5),'left'))+
 details('Parameter catalogue',table(['Label','Field','Unit','Definition'],unpack(D.definitions,4),'left'))+
 details('Recorded channels',esc(r.fields.join(' · ')))+
 details('Thresholds and assumptions',`<pre>${esc(JSON.stringify(C,null,2))}</pre>`)+
 note('Plots use reduced traces including selected extrema and event neighborhoods. Calculations use all samples. Report contains selected vehicle calibration data. Handle as an engineering record. Road geometry © OpenStreetMap contributors, ODbL. Terrain from Mapzen Terrain Tiles, EU-DEM and USGS. Weather where indicated © Open-Meteo, CC BY 4.0.')}
function render(){
 r=R[selection];k=r.k;P=r.parameters;T=r.trace;charts=[];domain=null;
 T.auxCurrent=T.aux.map((v,i)=>v*1000/T.voltage[i]);
 $('#report').innerHTML=section(0,overview())+section(1,config())+section(2,route())+section(3,economy())+section(4,ledger())+components()+section(14,diagnostics())+section(15,sensitivity())+section(16,comparison())+section(17,actions())+section(18,quality())+section(19,nativePanel('Vehicle')+methods());
 if($('#bins')){let b=$('#bins');b.onchange=()=>$('#distribution').innerHTML=binTable(Object.values(r.bins)[+b.value]);b.onchange()}
 document.querySelectorAll('.targetGrid td').forEach(td=>td.dataset.status=td.textContent);
 paintMap(1,[3,4,6,7]);paintMap(2,[5,8]);paintMap(3,[0,1]);paintMap(4,[2]);paintMap(5,[9]);
 document.querySelectorAll('[data-ev]').forEach(b=>b.onclick=()=>episode(+b.dataset.ev));episode(0);link();bindNative();mark()
}
function mark(){let i=0;document.querySelectorAll('section').forEach(a=>{if(a.getBoundingClientRect().top<110)i=+a.id.slice(1)});document.querySelectorAll('nav a').forEach(a=>a.classList.toggle('on',a.hash==='#s'+i))}
$('#run').innerHTML=R.map((a,i)=>`<option value="${i}">${i+1} · ${esc(a.route.name)} · ${esc(a.stopReview.mode)}${i?'':' (reference)'}</option>`).join('');
$('#run').onchange=e=>{selection=+e.target.value;render();window.scrollTo(0,0)};
$('#meta').innerHTML='ANALYSIS '+D.version+'<br>'+R.length+' simulated run(s) · '+D.matlab;
$('nav').innerHTML=tags.map((s,i)=>enabled(i)?`${({0:'<h4>REVIEW</h4>',5:'<h4>SUBSYSTEMS</h4>',14:'<h4>DECISIONS</h4>'})[i]||''}<a href="#s${i}"><span>${pad(i)}</span>${s}</a>`:'').join('');
$('#axis').onchange=$('#reset').onclick=()=>{domain=null;redraw()};
$('#csv').onclick=()=>{let keys=Object.keys(k),q=x=>'"'+String(x??'').replaceAll('"','""')+'"',a=document.createElement('a');
let rows=[['KPI','Unit',...R.map(x=>x.file)],...keys.map(key=>[key,units[key],...R.map(x=>x.k[key])])];
a.href=URL.createObjectURL(new Blob([rows.map(row=>row.map(q).join(',')).join('\r\n')],{type:'text/csv'}));a.download='EVBus_KPIs.csv';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),3000)};
let timer;window.onresize=()=>{clearTimeout(timer);timer=setTimeout(redraw,150)};window.onscroll=mark;window.onbeforeprint=redraw;window.onafterprint=redraw;
render();

function waterfall(items){
 let sum=0,steps=items.map(([name,v])=>[name,sum,sum+=v,v]);
 steps.push(['Net terminal',0,k.net,k.net]);
 const lo=Math.min(0,...steps.map(a=>a[2])),hi=Math.max(0,...steps.map(a=>a[2])),x=v=>165+570*(v-lo)/(hi-lo||1);
 return '<div class="scroll"><svg style="min-width:620px;width:100%" viewBox="0 0 842 376" role="img" aria-label="Cumulative energy demand in kWh"><g font-size="13" fill="#203948">'+steps.map(([name,a,b,v],j)=>{
 const y=9+28*j,end=j===steps.length-1;
 return '<text x="0" y="'+(y+13)+'">'+name+'</text><rect rx="2" x="'+Math.min(x(a),x(b))+'" y="'+y+'" width="'+Math.max(1,Math.abs(x(a)-x(b)))+'" height="16" fill="'+(end?'#18394f':v<0?'#cb7028':'#07867c')+'"/><text text-anchor="end" x="837" y="'+(y+13)+'">'+num(v,3)+'</text>'+(end?'':'<path d="M'+x(b)+' '+(y+16)+'v12" stroke="#657e8a" stroke-dasharray="3 2"/>')
 }).join('')+'</g></svg></div>'+note('Teal adds demand. Orange offsets demand. The final bar includes the signed balance residual. Values are in kWh.');
}


function targetRows(actual){
 return Object.entries(ruleNames).map(([key,name])=>{
  const minimum=['capture','efficiency'].includes(key),t=C.targets[key],v=actual[key];
  const gap=t==null||v==null?null:(minimum?v-t:t-v);
  const status=t==null?'Unclassified':v==null?'Unavailable':gap>=0?'Met':'Review';
  return [name,v==null?'—':num(v,3),t==null?'—':(minimum?'≥ ':'≤ ')+t,gap==null?'—':Math.abs(gap)<.0005&&gap!==0?(gap<0?'−':'＋')+'<0.0005':num(gap,3),status];
 });
}
function targetSummary(actual){
 const rows=targetRows(actual),miss=rows.filter(x=>x[4]==='Review'),met=rows.filter(x=>x[4]==='Met').length;
 const open=rows.length-miss.length-met;
 return '<div class="call '+(miss.length?'warn':'')+'"><a href="#targetPanel"><b>Engineering targets</b></a> &nbsp; '+met+' met · '+miss.length+' for review'+(open?' · '+open+' unassessed':'')+(miss.length?' &nbsp; '+miss.map(x=>x[0].split(' · ')[0]).join(', '):'')+'</div>';
}
function targetPanel(actual){
 const overrides=C.targetOverrides.map(key=>ruleNames[key].split(' · ')[0]);
 return '<div id="targetPanel">'+table(['Measure','Actual','Target','Margin','Status'],targetRows(actual),'targetGrid')+'</div>'+
 note('A negative margin indicates a missed target. Percentage margins are in percentage points. The same provisional targets apply across routes. Check grade, stops, load and weather before attributing a miss to the vehicle.')+
 note('Source: EngineeringTargets.xlsx, Targets sheet.'+(overrides.length?' Temporary overrides for '+overrides.join(', ')+'.':'')+' Blank targets remain unclassified.');
}

function nativeSeries(row){
 const expr=row[2],key=expr.match(/logout\.(\w+)/)?.[1];
 return r.native[expr==='logout.'+key?key:'Excel_'+key];
}
function nativePanel(group){
 const rows=unpack(r.signalRows,7).filter(a=>group==='Vehicle'?!['Drive','Battery'].includes(a[0]):a[0]===group);
 const available=rows.filter(a=>nativeSeries(a));
 if(!available.length)return note('No native signals available for this subsystem.');
 const choice=available[0],id='native'+group;
 const hint=group==='Vehicle'?'Calculated rows apply workbook expressions to saved signals. Drive and battery channels are in their respective sections.':group==='Battery'?'Current and terminal power are positive while charging. The consumption plots reverse the power sign to show discharge as positive. Total battery heat and per-pack loss use separate channels.':'DC power is positive in traction. The two installed motors share the load. Channels for motors 3 and 4 are reserved. Motor losses exclude inverter losses.';
 return box(group==='Vehicle'?'Vehicle signals by subsystem':'Signals and workbook calculations',note(hint)+'<div class="nativePicker">'+select(id,available.map(a=>a[0]+' · '+(a[2].length>75?a[1]:a[2])+' ('+a[3]+')'))+
 chart([nativeSeries(choice)],[choice[1]],choice[3],{nativeGroup:group,available})+'</div>'+
 details('Signal names, units and full-run ranges',table(['System','Measure','Signal or expression','Unit','Minimum','Maximum','Source'],rows,'left')));
}
function bindNative(){
 for(const o of charts.filter(x=>x.nativeGroup)){
  const pick=$('#native'+o.nativeGroup);
  if(!pick)continue;
  pick.onchange=()=>{
   const row=o.available[+pick.value];
   o.keys=[nativeSeries(row)];o.labels=[row[1]];o.u=row[3];
   const legend=pick.parentNode.querySelector('.legend');
   legend.querySelector('b').textContent=row[1];legend.querySelector('span').textContent=o.u;
   o.el.setAttribute('aria-label',row[1]+' in '+o.u);draw(o);
  };
 }
}

function gearboxReview(){
 const g=r.gearSummary,rows=g.byGear;
 const largest=rows.reduce((best,x)=>x[4]>best[4]?x:best);
 const verdict=k.gearLoss>1e-8?'Gear '+largest[0]+' accounts for '+num(100*largest[4]/k.gearLoss,1)+'% of gearbox losses and '+num(100*largest[1]*60/k.duration,1)+'% of the trip time. Compare operating time and input load before judging gear efficiency.':'No gearbox dissipation was recorded.';
 return cards([['Gearbox energy loss',k.gearLoss,'kWh',num(k.gearPeakLoss,2)+' kW peak',3],['Drive efficiency',k.gearDriveEfficiency,'%','Gearbox output / input'],['Recovery efficiency',k.gearRegenEfficiency,'%','Recovered shaft / reverse input'],['Loss intensity',k.km>0?k.gearLoss*1000/k.km:null,'Wh/km','Actual distance']])+
 box('Loss by gear',table(['Gear','Minutes','Drive kWh lost','Regen kWh lost','Total kWh lost','Peak loss kW','Peak |Nm|','Peak rpm'],rows.map(row=>row.map((x,i)=>i===0?String(x):num(x,i>=2&&i<=4?4:2))))+note(verdict)+note('Positive loss reduces output during traction. During regeneration it reduces energy reaching the motor shafts. The axle is accounted for separately.'))+
 (g.mapped?mapBox(5,[9])+note('The saved gearbox calibration uses combined signed input torque and shared motor rpm. Each gear has an independent page. Values are assumed and exclude unloaded drag. The model interpolates within each page.'):note('Historical run without a gearbox calibration. No retrofit was applied.'))+
 box('Gearbox power balance',chart(['shaft','gearPower'],['Combined input','Gearbox output'],'kW',{dash:true})+note('Input minus output equals dissipated power. Peak absolute residual '+num(k.gearResidual,6)+' kW.'));
}
