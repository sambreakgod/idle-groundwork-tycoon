// Run from the repository root with Node.js and sharp installed.
const sharp = require('sharp');

const writes = [];

let s,seed=547
function rnd(n=1){seed=seed*16807%2147483647;return seed/2147483647*n}
const ink='#343946'
function put(v){s+=v}
function start(w,h){s='<svg xmlns="http://www.w3.org/2000/svg" width="'+w+'" height="'+h+'" stroke-linejoin="round" stroke-linecap="round">'}
function finish(name) {
  writes.push(sharp(Buffer.from(s + '</svg>'))
    .png({ palette: true, quality: 95, dither: 0.35 })
    .toFile('assets/' + name + '.png'));
}
function path(d,c,e='none',w=2){put('<path d="'+d+'" fill="'+c+'" stroke="'+e+'" stroke-width="'+w+'"/>')}
function rect(x,y,w,h,c,e='none',r=0){put('<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" rx="'+r+'" fill="'+c+'" stroke="'+e+'" stroke-width="2"/>')}
function dot(x,y,r,c,h=r,e='none'){put('<ellipse cx="'+x+'" cy="'+y+'" rx="'+r+'" ry="'+h+'" fill="'+c+'" stroke="'+e+'" stroke-width="2"/>')}
function group(t){put('<g transform="'+t+'">')}
function end(){put('</g>')}
function at(x,y,z=1){group('translate('+x+' '+y+') scale('+z+')')}
function bush(x,y,r,flower=false){
dot(x+5,y,r*1.28,'#346354',r*.42)
for(let j=0;j<3;j++)for(let i=0;i<10;i++){
 let k=r*(.3+rnd(.24)),u=x+(i-5)*r*.17,v=y-r*(.17+j*.24+rnd(.23))
 dot(u,v,k,['#236258','#39865a','#76b949'][j],k*.87)
 if(j==2){dot(u-3,v-k*.42,k*.5,'#a4d84c',k*.3);if(flower&&rnd()>.4)dot(u,v+4,4,rnd()>.5?'#ff8267':'#fff0aa')}
}}
function fence(x,y,n,sign){
 group('matrix('+sign+' 0.55 0 1 '+x+' '+y+')')
 for(let i=0;i<n;i++){at(i*17,0);path('M0 0V-59L8 -65 17 -59V0Z',i%2?'#c4834b':'#d69958','#724333');path('M4 -52V-10','none','#f6bd77',2);end()}
 rect(0,-21,n*17,8,'#965537','#6c4236')
 for(let i=0;i<n;i+=5)rect(i*17,-70,10,73,'#865038',ink)
 end()
}
function barrier(x,y,sign){
 group('matrix('+sign+' 0.55 0 1 '+x+' '+y+')')
 for(let u of [6,106]){rect(u-7,-6,24,8,ink);rect(u,-65,9,63,'#f67b30',ink);dot(u+4,-68,8,'#ffba23',8,ink)}
 rect(0,-60,126,25,'#fff3de',ink)
 for(let i=0;i<4;i++)path('M'+(2+i*31)+' -36l11 -23h17l-11 23z','#fa5334')
 rect(3,-26,116,8,'#fa7435',ink)
 end()
}
function renderHouse(art, [x, y, width, height]) {
  // Put the contact shadow at the foundation, keeping the plot itself clear.
  dot(x+20,y-14,width*.59,'#32463852',height*.15);
  dot(x+4,y-14,width*.47,'#30534369',height*.089);
  put(`<image x="${x-width/2}" y="${y-height}" width="${width}" height="${height}" href="data:image/png;base64,${art.toString('base64')}"/>`);
}

const scenes = [
  { grass: '#7ca85c', light: '#b9cf79', house: [625,411,313,352], accent:'#d88b48', avenue:'#3b484f', plants:'#edbf63' },
  { grass: '#8aa467', light: '#c8d59a', house: [496,411,422,326], accent:'#b4aaa1', avenue:'#4e5560', plants:'#eac3a6' },
  { grass: '#548b63', light: '#a6c780', house: [686,420,349,375], accent:'#b96742', avenue:'#344951', plants:'#e1b8ec' },
  { grass: '#85ad6b', light: '#c6d28d', house: [531,405,341,344], accent:'#e1b16b', avenue:'#575364', plants:'#f0a8ab' },
  { grass: '#739568', light: '#b7ca89', house: [635,416,374,368], accent:'#d99064', avenue:'#505660', plants:'#f0c67f' }
];

function flowerBorder(x,y,angle,colour,width) {
  group(`translate(${x} ${y}) rotate(${angle})`);
  dot(width/2,0,width*.57,'#273f375a',17);
  dot(width/2,-3,width*.52,'#795843',12);
  for(let i=0;i<width/6;i++){
    const a=rnd(width), b=4-rnd(15), size=2+rnd(5);
    path(`M${a} ${b}q-9 -10 -9 -18q7 1 11 12q4 -11 12 -11q1 12 -14 17z`,['#285f48','#43805a','#83a953'][i%3]);
    if(i%2===0) {
      dot(a,b-11,size,colour,size*.8);
      dot(a-1,b-12,1.5,'#fff0bc');
    }
  }
  end();
}

function road(site, side) {
  group(`matrix(${side} -.55 0 1 490 795)`);
  rect(0,-56,820,306,scenes[site].avenue);
  rect(0,-55,820,52,'#9e9890');
  rect(0,-55,820,39,'#dad0b8');
  for(let x=0;x<820;x+=29){
    const tint=['#d8ccb7','#c8bfaa','#e2d9c2','#bfb9a9'][Math.floor(rnd(4))];
    rect(x+2,-53,25,36,tint);
    path(`M${x+3} -51h24M${x+3} -17v-34`,'none','#f0e5c9',1);
  }
  rect(0,-14,820,9,'#a7a399');
  rect(0,-12,820,3,'#f2e6c2');
  for(let i=0;i<240;i++) {
    const x=rnd(820), y=6+rnd(160);
    dot(x,y,1+rnd(4),i%3===0?'#acb2b13b':'#132e3a37',.45+rnd(1.6));
  }
  for(let i=0;i<10;i++)rect(31+i*102,88,52,4,'#e9e1c6');
  for(let y of [7,16])path(`M14 ${y}H825`,'none','#efc264',3);
  for(let x of [111,371,626]){
    rect(x,-9,31,14,'#323d41','#263134',3);
    for(let v=0;v<6;v++)rect(x+3+v*4,-6,1.5,8,'#82938c');
  }
  end();
}

function lamppost(x,y) {
  at(x,y);
  dot(19,2,34,'#24444270',10);
  path('M0 0V-127q0 -20 21 -20h12','none','#243b43',7);
  path('M-2 -4v-121q0 -18 16 -19','none','#8c9890',2);
  path('M14 -147l12 -6 22 3 6 8 -27 1z','#304551',ink);
  path('M25 -143h27l-4 4H29Z','#ffdf8a');
  dot(0,0,10,'#344b4c',4);
  end();
}

function materials(site) {
  if(site===0){
    at(108,448);
    dot(21,3,51,'#374b3860',13);
    path('M-35 -38l57 -22 51 26 -47 29z','#94b6ad',ink);
    path('M-28 -36l53 24 41 -24 -7 26L24 6l-45 -20z','#36746f',ink);
    path('M-18 -37l44 -15 30 18 -30 14z','#6d594a',ink);
    for(let i=0;i<9;i++) path(`M${-8+i*5} ${-35-i%3*5}l8 -6 8 5 -8 5z`,i%2?'#ab7657':'#5a6871',ink,1);
    end();
  } else if(site===1 || site===3){
    for(let stack=0;stack<3;stack++){
      at(773+stack*47,532+stack*23);
      dot(0,5,42,'#294f475d',15);
      for(let layer=0;layer<3;layer++){
        const yy=-layer*8;
        path(`M-34 ${yy-10}L0 ${yy+9}l34 -19L0 ${yy-29}z`,['#a69b88','#c6b599','#e0c9a8'][layer],ink,1.5);
        path(`M-32 ${yy-10}L0 ${yy+7}l32 -17`,'none','#f5dec0',2);
      }
      end();
    }
  } else if(site===2){
    for(let i=0;i<5;i++){at(762+i*12,528-i*8);
      path('M-43 -29l88 48','none','#773f2b',19);
      path('M-43 -31l88 48','none','#d97b49',13);
      path('M-43 -35l88 48','none','#ffbd72',4);
      dot(46,19,7,'#58382e',8,'#df8b55');end();}
  } else {
    for(let i=0;i<7;i++){
      at(754+i%3*31,495+Math.floor(i/3)*15+i%3*16);
      path('M-20 -16L0 -27 22 -15 1 -4Z','#dbd0b7',ink,1);
      path('M-20 -16L1 -4V6L-20 -5Z','#b4a58b',ink,1);
      path('M1 -4l21 -11v9L1 6Z','#8c867e',ink,1);
      end();
    }
  }
}

async function drawScenery() {
const houses = await Promise.all(scenes.map((_, index) => sharp(`tools/art/house-${index}.webp`).png().toBuffer()));
for(let site=0;site<scenes.length;site++){
  seed = 7703 + site*619;
  const scene=scenes[site];
  start(1000,850);
  put(`<defs><radialGradient id="lawn" cx=".26" cy=".28" r=".85"><stop stop-color="${scene.light}"/><stop offset="1" stop-color="${scene.grass}"/></radialGradient><pattern id="mow" width="100" height="100" patternUnits="userSpaceOnUse" patternTransform="rotate(28)"><rect width="48" height="100" fill="#4f855622"/></pattern></defs>`);
  rect(0,0,1000,850,'url(#lawn)');
  rect(0,0,1000,850,'url(#mow)');
  for(let i=0;i<2050;i++){
    const x=rnd(1000),y=rnd(850);
    dot(x,y,2+rnd(5),i%3===0?'#ebef9d45':'#37684630',.8+rnd(1.6));
    if(i%3===0)path(`M${x} ${y}q-6 -9 -8 -9q8 1 9 7q1 -6 7 -8l-3 10z`,'#b9d77e');
  }
  for(let i=-1;i<15;i++)bush(i*80,77+rnd(63),68);
  for(let i=0;i<10;i++){
    const x=69+i*66;
    dot(x,151,49,'#274d4051',15);
  }
  road(site,-1);
  road(site,1);
  for(let [x,y] of [[58,390],[937,410],[260,226]]){
    dot(x+20,y+5,63,'#36594764',21);
    path(`M${x-13} ${y}q8 -41 3 -96h17l10 95z`,'#76553e',ink);
    path(`M${x-2} ${y-5}l5 -84 4 24`,'none','#c89865',3);
    bush(x,y-87,67);bush(x+13,y-128,54);bush(x-8,y-156,44);
  }
  fence(387,227,21,-1);
  fence(816,325,12,1);
  flowerBorder(65,429,-27,scene.plants,236);
  flowerBorder(783,365,28,scene.plants,172);
  // Path leading from the house to the plot.
  at(scene.house[0],scene.house[1]);
  for(let n=0;n<5;n++){
    at(-n*20+13,n*11+8);
    path('M-22 -1L0 -14 25 0 2 13Z',n%2?'#c7bba5':'#decfb4','#7f8068',1);
    path('M-19 -1L0 -12 22 0','none','#f8e5bb',2);
    end();
  }
  end();
  renderHouse(houses[site],scene.house);
  for(let i=0;i<5;i++)bush(911-i*20,483-i*11,18,i%2===0);
  lamppost(55,558);
  lamppost(922,603);
  materials(site);
  barrier(112,561,1);barrier(686,664,-1);
  finish('lane'+site);
}
}

async function main() {
await drawScenery();
const ground = [
  '#81a752','#986645','#714e45','#b68a61','#92b775','#8a8985',
  '#afa697','#a9a49c','#ad7563','#69483e','#69483e','#69483e',
  '#7aae68','#818e91','#c3b69d','#d5c7a8'
];
const pavingRows = [5,8,13,14,15];
start(9*88,ground.length*50);
for(let row=0;row<ground.length;row++) for(let col=0;col<9;col++){
  seed=521+row*947+col*353;
  at(col*88+44,row*50+25);
  const diamond='M-43 0L0 -24 43 0 0 24Z';
  const clipping='tile'+row+'_'+col;
  put(`<defs><clipPath id="${clipping}"><path d="${diamond}"/></clipPath></defs><g clip-path="url(#${clipping})">`);
  path(diamond,ground[row]);
  path('M-43 0L0 -24 43 0 0 -17Z','#fff9cb24');
  if(pavingRows.includes(row)){
    group('matrix(1 .55 -1 .55 0 -23)');
    const large=row===15;
    const blockW=large?42:21, blockH=large?21:10.5;
    for(let y=0;y<42;y+=blockH)for(let x=0;x<42;x+=blockW){
      rect(x,y,blockW,blockH,ground[row],'#5e5750');
      rect(x+1.5,y+1,blockW-3,blockH-2,rnd()>0.5?'#fff0cb34':'#50372e23');
      rect(x+2,y+1.5,blockW-4,1.5,'#fff3db70');
    }
    end();
  }
  for(let i=0;i<48;i++){
    const a=rnd(2)-1, b=rnd(2)-1, x=(a-b)*21, y=(a+b)*12;
    if(row===6){
      path(`M${x-3} ${y}l2 -3 5 1 1 3 -4 2z`,['#7d756c','#dfd3ba','#a69a8e','#c8bba9'][i%4],'#68605d85',.5);
    } else {
      dot(x,y,.5+rnd(2.4),rnd()>.52?'#43332a36':'#fff6ce3c',.3+rnd(1));
    }
    if([0,4,12].includes(row) && i%3===0)
      path(`M${x} ${y}q-5 -5 -6 -10q5 2 7 6q3 -7 6 -8l-2 11z`,i%2?'#bed382':'#5d914e');
  }
  if([2,9,10,11].includes(row)) {
    path('M-41 0L0 -22 42 0 4 -13Z','#30293663');
    path('M-36 5L0 23 35 5','none','#dca373',2);
  }
  if([3,7].includes(row)) for(let t=-1;t<2;t++)
    path(`M${-31+t*8} ${-10-t*5}l51 27`,'none','#4b393345',2);
  end();
  end();
}
finish('ground');
await Promise.all(writes);
}

main().catch(error => { console.error(error); process.exitCode=1; });
