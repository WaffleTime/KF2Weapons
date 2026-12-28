// KF2 P90 fire on ScrN's looping fire: Start -> Loop -> End in full auto,
// one anim from the hip and a random one of three on iron sights in semi.
class KFWeap_SMGFire extends ScrnHighROFFire;

var name FireStartAnim, FireStartAimedAnim;
var float FireStartTime;        // seconds of start anim before the loop takes over
var float SemiFireRate;
var name IronShots[3];

var transient float LoopAt;
var transient bool bLooping, bLoopAimed;

// Semi-auto only: the FireLoop state has its own ModeDoFire
event ModeDoFire()
{
    if ( !AllowFire() )
        return;

    super.ModeDoFire();

    if ( bWaitForRelease )
        NextFireTime += (SemiFireRate - default.FireRate) / GetFireSpeed();
}

// Single shots. FireLoop overrides this with an empty function.
function PlayFiring()
{
    if ( KFWeap.bAimingRifle )
        FireAimedAnim = IronShots[Rand(3)];

    FireCount = 0;      // never let KFFire swap in the loop anim
    super.PlayFiring();
}

// Only play the end anim if the loop, or its start, is what's on screen. Covers switching
// to full auto with a single shot still playing or the button still held.
function PlayFireEnd()
{
    local name Seq;
    local float Frame, Rate;

    Weapon.GetAnimParams(0, Seq, Frame, Rate);

    if ( Seq == FireLoopAnim || Seq == FireLoopAimedAnim || Seq == FireStartAnim || Seq == FireStartAimedAnim )
        super.PlayFireEnd();
}

function StartLoop()
{
    local name Anim;

    bLooping = true;
    bLoopAimed = KFWeap.bAimingRifle;

    if ( bLoopAimed )
        Anim = FireLoopAimedAnim;
    else
        Anim = FireLoopAnim;

    Weapon.LoopAnim(Anim, FireLoopAnimRate * GetFireSpeed(), 0.0);
}

state FireLoop
{
    function BeginState()
    {
        local name Anim;

        super.BeginState();

        bLooping = false;
        if ( KFWeap.bAimingRifle )
            Anim = FireStartAimedAnim;
        else
            Anim = FireStartAnim;

        if ( Weapon.HasAnim(Anim) )
        {
            Weapon.PlayAnim(Anim, GetFireSpeed(), TweenTime);
            LoopAt = Level.TimeSeconds + FireStartTime / GetFireSpeed();
        }
        else
            StartLoop();
    }

    function ModeTick(float dt)
    {
        super.ModeTick(dt);

        if ( !IsInState('FireLoop') )
            return;

        // Start anim is over, or the player raised or lowered the sights
        if ( (!bLooping && Level.TimeSeconds >= LoopAt) || (bLooping && bLoopAimed != KFWeap.bAimingRifle) )
            StartLoop();
    }
}

defaultproperties
{
    FireStartAnim="ShootLoop_Start"
    FireStartAimedAnim="ShootLoop_Iron_Start"
    FireStartTime=1.0
    FireLoopAnim="ShootLoop"
    FireLoopAimedAnim="ShootLoop_Iron"
    FireLoopAnimRate=1.0
    FireEndAnim="ShootLoop_End"
    FireEndAimedAnim="ShootLoop_Iron_End"
    FireAnim="Shoot"
    FireAimedAnim="Shoot_Iron"
    IronShots(0)="Shoot_Iron"
    IronShots(1)="Shoot_Iron2"
    IronShots(2)="Shoot_Iron3"
    FireAnimRate=1.0

    FireRate=0.0667
    SemiFireRate=0.1
    DamageMax=30
    Spread=0.015
    Momentum=8500.000000
    MaxPenetrations=0
    DamageType=class'DamTypeBullpup'
    AmmoClass=class'P90Ammo'

    RecoilRate=0.063
    maxVerticalRecoilAngle=80
    maxHorizontalRecoilAngle=60
    bFiringDoesntAffectMovement=True
    RecoilVelocityScale=0.5

    // Placeholder M4 sounds
    FireSoundRef="KF_M4RifleSnd.M4Rifle_Fire_Single_M"
    StereoFireSoundRef="KF_M4RifleSnd.M4Rifle_Fire_Single_S"
    AmbientFireSoundRef="KF_M4RifleSnd.M4Rifle_Fire_Loop"
    FireEndSoundRef="KF_M4RifleSnd.M4Rifle_Fire_Loop_End_M"
    FireEndStereoSoundRef="KF_M4RifleSnd.M4Rifle_Fire_Loop_End_S"
    NoAmmoSoundRef="KF_AK47Snd.AK47_DryFire"

    FlashEmitterClass=class'ROEffects.MuzzleFlash1stSTG'
    ShellEjectBoneName="Shell_eject"
    ShellEjectClass=class'ROEffects.KFShellEjectM4Rifle'

    ShakeRotMag=(X=50.000000,Y=50.000000,Z=300.000000)
    ShakeRotRate=(X=5000.000000,Y=5000.000000,Z=5000.000000)
    ShakeRotTime=0.750000
    ShakeOffsetMag=(X=6.000000,Y=3.000000,Z=7.000000)
    ShakeOffsetRate=(X=1000.000000,Y=1000.000000,Z=1000.000000)
    ShakeOffsetTime=1.250000
    BotRefireRate=0.990000
    aimerror=42.000000
}
