class MosinNagantFire extends ScrnFire;

var() array<name> FireAnims, FireAnimsIron;

// No firing while the reload anim is playing. The weapon blocks StartFire too, this is the
// fire-mode side of it (covers the server, and anything that asks AllowFire directly).
simulated function bool AllowFire()
{
    if (KFWeap != none && KFWeap.bIsReloading)
        return false;

    return Super.AllowFire();
}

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
    RecoilRate=0.120000
    StereoFireSoundRef="KF2_Weapons.Mosin.MosinFire_ST"
    Momentum=18000.000000
    bPawnRapidFireAnim=True
    bWaitForRelease=True
    bModeExclusive=False
    bAttachSmokeEmitter=True
    TransientSoundVolume=1.800000
    FireLoopAnim=
    FireEndAnim=
    FireSound=none
    FireSoundRef="KF2_Weapons.Mosin.MosinFire_M"
    NoAmmoSound=Sound'KF_RifleSnd.Rifle_DryFire'
    FireForce="ShockRifleFire"
    FireRate=1.3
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
    TweenTime=0.025

    // custom fire anims
    FireAnims(0)="Shoot"
    FireAnims(1)="Shoot"
    FireAnims(2)="Shoot"
    FireAnimsIron(0)="Shoot_Iron"
    FireAnimsIron(1)="Shoot_Iron2"
    FireAnimsIron(2)="Shoot_Iron3"

    // Custom
    MaxPenetrations=3
    PenDmgReduction=0.75
    maxVerticalRecoilAngle=2000
    maxHorizontalRecoilAngle=500
    DamageMin=10
    DamageMax=250
    DamageType=class'DamTypeMosin'
    AmmoClass=Class'MosinNagantAmmo'
    bFiringDoesntAffectMovement=true
    RecoilVelocityScale=0.5
	ShellEjectClass=None
	ShellEjectBoneName=Shell_eject
}
