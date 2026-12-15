# Round 2: the eight transitions, as built (r2_trans.py). S = the scratch folder, P = the pack folder.
S=$SCRATCH; P=$PACKS; O=$P/round2; M=$S/w8/ages/work; K=$S/r2/keys/keys.json; T="$S/venv/bin/python $S/scripts/r2_trans.py"
MST=$P/middle-stand-v4/frame-00.png,92,708; MSE=$P/middle-seat-v4/frame-00.png,221,498; MW=$P/middle-walk-v4/frame-00.png,152,710
OST=$P/old-stand-v4/frame-00.png,122,680; OSE=$P/old-seat-v4a/frame-00.png,196,489; OW=$P/old-walk-v4/frame-00.png,153,684
$T $O/middle-stop $M/r2-mstop-c1/matte --fig mid --win 0,64 --first $MW --first-loop-dir $P/middle-walk-v4 --last $MST --road --road-first 16.232 --rate-map 0:1.033,30:0.9,55:0.8 --keys $K
$T $O/middle-start $M/r2-mstart-c1/matte --fig mid --win 3,95 --first $MST --last $P/middle-walk-v4,152,710 --search-last 60,95 --flow-sigma 1 --blend-last 2 --last-static --road --road-last 16.232 --rate-map 3:0.8,40:0.9,80:1.033 --keys $K
$T $O/middle-sit $M/r2-msit-c1/matte --fig mid --snap-ground --win 4,80 --first $MST --last $MSE --keys $K
$T $O/middle-rise $M/r2-mstand-c1/matte --fig mid --snap-ground --win 0,88 --first $MSE --last $MST --search-last 80,95 --keys $K
$T $O/old-stop $M/r2-ostop-c1/matte --fig old --win 0,85 --skip 17:28 --skip-hard --first $P/round2/old-walk-v4b/frame-00.png,153,684 --first-loop-dir $P/round2/old-walk-v4b --last $OST --search-last 85,143 --road --road-first 5.457 --rate-map 0:0.4333,10:0.5,66:0.5,80:0.8 --keys $K
$T $O/old-start $M/r2-ostart-c1/matte --fig old --win 10,100 --skip 77:119 --first $OST --last $P/round2/old-walk-v4b,153,684 --search-last 100,143 --road --road-last 5.457 --rate-map 14:0.8,30:0.5,125:0.5,136:0.4333 --keys $K
$T $O/old-sit $M/r2-osit-c2/matte --fig old --snap-ground --win 2,185 --first $OST --last $OSE --keys $K
$T $O/old-rise $M/r2-ostand-c1/matte --fig old --win 0,120 --first $OSE --last $OST --search-last 120,165 --snap-ground --shift-ramp 88:128:-14 --road --road-from 88 --keys $K
