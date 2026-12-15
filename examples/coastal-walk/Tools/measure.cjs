// Compute image registration away from the walker. Positive offsets = travel to the left.
const sharp=require('sharp'),fs=require('fs')
async function check(){
 let imgs=await Promise.all(Array.from({length:40},(_,i)=>sharp(__dirname+'/../extracted/'+i+'.png').flatten({background:'#cfdbd1'}).greyscale().raw().toBuffer()))
 let report=[]
 for(let [name,lo,hi,expected] of [['dunes',84,100,249/40],['road',116,133,9],['near',143,161,11]]){
   let delta=[]
   for(let f=0;f<40;f++){
    let im=imgs[f],im2=imgs[(f+1)%40],scores=[]
    for(let d=-14;d<=14;d++){
     let sum=0
     for(let y=lo;y<hi;y++)for(let x=18;x<541;x++){
       if(x>161&&x<319)continue
       sum+=Math.abs(im[560*y+x+d]-im2[560*y+x])
     }
     scores.push([sum,d])
    }
    scores.sort((a,b)=>a[0]-b[0])
    delta.push(scores[0][1])
   }
   console.log(name,delta.join(' '), 'wrap',delta[39])
   if(!delta.every(x=>Math.abs(x-expected)<=1)) throw Error(name)
   report.push({band:name,sourceRowRange:[lo,hi-1],expectedMovementLeftPx:expected,measuredMovementLeftPx:delta})
 }
 fs.writeFileSync(__dirname+'/../Validation/registration.json',JSON.stringify({note:'Best integer shift by summed absolute luma difference outside the figure. Entry 39 includes the loop seam. Uses extracted glyphs, not iOS recordings.',report},null,2))
}
check().catch(e=>{console.error(e);process.exit(1)})
