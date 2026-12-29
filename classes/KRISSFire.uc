class KRISSFire extends KFWeap_SMGFire;

defaultproperties
{
     FireRate=0.05
     SemiFireRate=0.05
     DamageMax=33
     Spread=0.015
     Momentum=8500.000000
     MaxPenetrations=0
     DamageType=class'DamTypeKRISS'
     AmmoClass=class'KRISSAmmo'

     RecoilRate=0.045
     maxVerticalRecoilAngle=50
     maxHorizontalRecoilAngle=80

     FireSoundRef="KF2_Weapons.KRISS.KRISS_Fire_M"
     StereoFireSoundRef="KF2_Weapons.KRISS.KRISS_Fire_S"
     AmbientFireSoundRef="KF2_Weapons.KRISS.KRISS_FireLoop"
     FireEndSoundRef="KF2_Weapons.KRISS.KRISS_FireEnd_M"
     FireEndStereoSoundRef="KF2_Weapons.KRISS.KRISS_FireEnd_S"
     NoAmmoSoundRef="KF_MP7Snd.MP7_DryFire"

     FlashEmitterClass=Class'ROEffects.MuzzleFlash1stMP'
     ShellEjectClass=class'KFMod.ShellEjectKriss'

     ShakeRotMag=(X=50.000000,Y=50.000000,Z=350.000000)
     ShakeRotRate=(X=5000.000000,Y=5000.000000,Z=5000.000000)
     ShakeRotTime=0.750000
     ShakeOffsetMag=(X=6.000000,Y=3.000000,Z=7.500000)
     ShakeOffsetRate=(X=1000.000000,Y=1000.000000,Z=1000.000000)
     ShakeOffsetTime=1.250000
     BotRefireRate=0.990000
     aimerror=42.000000
}
