import json, subprocess, os
D="/mnt/user-data/uploads/Realmlings/voice lines"
OUT="/home/claude/realmlings-godot/assets/audio/voice_lines"
os.makedirs(OUT, exist_ok=True)
S=json.load(open('/tmp/vo/segs.json'))
NAME={"Wayfinder_move":"wayfinder_mv","Wayfinder_select":"wayfinder_sel","strider_movement":"strider_mv","strider_select":"strider_sel",
 "scout_movement":"scout_mv","scout_select":"scout_sel","mason_move":"mason_mv","mason_select":"mason_sel","wright_movement":"wright_mv",
 "wright_select":"wright_sel","mage_movement":"mage_mv","mage_select":"mage_sel","warlock_movement":"warlock_mv","warlock_select":"warlock_sel",
 "druid_movement":"druid_mv","druid_select":"druid_sel","Realmling_infantry_attack":"infantry_mv","realmling_infantry_select":"infantry_sel",
 "berserker_move":"berserker_mv","berserker_select":"berserker_sel","Protector_movement":"protector_mv","Protector_select":"protector_sel",
 "Champion_movement":"champion_mv","Champion_select":"champion_sel","Ogre_movement":"ogre_mv","Ogre_Select":"ogre_sel"}
counts={}
for f,ss in S.items():
    base=NAME[f[:-4]]
    for i,(a,b) in enumerate(ss):
        a=max(0,a-0.06); b=b+0.15; d=b-a
        out=f"{OUT}/{base}_{i+1}.mp3"
        subprocess.run(['ffmpeg','-v','error','-y','-ss',str(a),'-t',str(d),'-i',f"{D}/{f}",'-af',
          f"loudnorm=I=-19:TP=-2:LRA=7,afade=t=in:d=0.02,afade=t=out:st={d-0.1:.3f}:d=0.1,aresample=44100",'-ac','1','-codec:a','libmp3lame','-b:a','128k',out],check=True)
    counts[base]=len(ss)
print(json.dumps(counts))
