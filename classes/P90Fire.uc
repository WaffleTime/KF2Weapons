// KF2 P90 fire on ScrN's looping fire: Start -> Loop -> End in full auto,
// one anim from the hip and a random one of three on iron sights in semi.
class P90Fire extends KFWeap_SMGFire;

defaultproperties
{
     FireRate=0.0667 //In KF2 it's 0.07 but the comment says 900 RPM
     SemiFireRate=0.1
     DamageMax=30
     Spread=0.015
     Momentum=8500.000000
     MaxPenetrations=0
     DamageType=class'DamTypeP90PDW'
     AmmoClass=class'P90Ammo'

     RecoilRate=0.063
     maxVerticalRecoilAngle=80
     maxHorizontalRecoilAngle=60

     FireSoundRef="KF2_Weapons.P90.P90_Single_M"
     StereoFireSoundRef="KF2_Weapons.P90.P90_Single_S"
     AmbientFireSoundRef="KF2_Weapons.P90.P90_FireLoop"
     FireEndSoundRef="KF2_Weapons.P90.P90_FireLoopEnd_M"
     FireEndStereoSoundRef="KF2_Weapons.P90.P90_FireLoopEnd_S"
     NoAmmoSoundRef="KF_AK47Snd.AK47_DryFire"

     FlashEmitterClass=class'ROEffects.MuzzleFlash1stSTG'
     ShellEjectClass=None // It's below the gun

     ShakeRotMag=(X=50.000000,Y=50.000000,Z=300.000000)
     ShakeRotRate=(X=5000.000000,Y=5000.000000,Z=5000.000000)
     ShakeRotTime=0.750000
     ShakeOffsetMag=(X=6.000000,Y=3.000000,Z=7.000000)
     ShakeOffsetRate=(X=1000.000000,Y=1000.000000,Z=1000.000000)
     ShakeOffsetTime=1.250000
     BotRefireRate=0.990000
     aimerror=42.000000
}
