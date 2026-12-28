class SPX464Fire extends ScrnFire;

var() array<name> FireAnims, FireAnimsIron;

event ModeDoFire()
{
    // Each list is indexed by its own length (iron used to be indexed by the hip list's length)
    if (KFWeap.bAimingRifle && FireAnimsIron.length > 0)
        FireAnim = FireAnimsIron[Rand(FireAnimsIron.length)];
    else if (FireAnims.length > 0)
        FireAnim = FireAnims[Rand(FireAnims.length)];

    super.ModeDoFire();
}

 //disables shell ejection
function FlashMuzzleFlash()
{
    super(InstantFire).FlashMuzzleFlash();
}

defaultproperties
{
    // vanilla
    RecoilRate=0.100000
    StereoFireSoundRef="KF2_Weapons.SPX464.SPX_Fire_1_ST"
    Momentum=18000.000000
    bPawnRapidFireAnim=True
    bWaitForRelease=True
    bModeExclusive=False
    bAttachSmokeEmitter=True
    TransientSoundVolume=1.800000
    FireLoopAnim=
    FireEndAnim=
    FireSound=none
    FireSoundRef="KF2_Weapons.SPX464.SPX_Fire_1_M"
    NoAmmoSound=Sound'KF_RifleSnd.Rifle_DryFire'
    FireForce="ShockRifleFire"
    FireRate=0.900000
    AmmoPerFire=1
    ShakeRotMag=(X=100.000000,Y=100.000000,Z=500.000000)
    ShakeRotRate=(X=10000.000000,Y=10000.000000,Z=10000.000000)
    ShakeRotTime=2.000000
    ShakeOffsetMag=(X=10.000000,Y=3.000000,Z=12.000000)
    ShakeOffsetRate=(X=1000.000000,Y=1000.000000,Z=1000.000000)
    ShakeOffsetTime=2.000000
    BotRefireRate=0.650000
    FlashEmitterClass=Class'ROEffects.MuzzleFlash1stKar'
    aimerror=0.000000
    Spread=0.007000

    // custom fire anims
    FireAnims(0)="Shoot"
    FireAnims(1)="Shoot"
    FireAnims(2)="Shoot"
    FireAnimsIron(0)="Shoot_Iron"
    FireAnimsIron(1)="Shoot_Iron2"
    FireAnimsIron(2)="Shoot_Iron3"

    // Custom
    MaxPenetrations=1
    PenDmgReduction=0.50
    maxVerticalRecoilAngle=1200 //800
    maxHorizontalRecoilAngle=350 //250
    DamageMin=10
    DamageMax=165 
    //in KF2 Winny does 80 damage and SPX does 165 damage that's 85 more damage and if we took KF1's Winny of 140 + 85 it'd be 225 damage but that'd be too much me thinks
    DamageType=class'DamTypeSPX'
    AmmoClass=Class'SPX464Ammo'
    bFiringDoesntAffectMovement=true
    RecoilVelocityScale=0.5
	ShellEjectClass=class'ROEffects.KFShellEjectEBR'
	ShellEjectBoneName=Shell_eject
}
