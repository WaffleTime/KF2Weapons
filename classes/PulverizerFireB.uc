// Heavy swing: detonates a shell when it connects with a zed.
// The server runs the melee trace in KF1, so no extra RPC is needed.
class PulverizerFireB extends PulverizerMeleeFire;

var float BlastConeCos;     // cosine of the cone half-angle
var float BlastMomentum;
var float BlastRecovery;    // no attacks while the blast animation plays
var float BlastBackOffset;  // start slightly behind the eyes to catch point-blank zeds
var string BlastSoundRef;
var float MeleeHeadScale;   // KF1 gives melee hits a bigger head hitbox

var() class<Emitter> ShellEjectClass;    // class of the shell eject emitter
var() Emitter ShellEjectEmitter;        // The shell eject emitter
var() name ShellEjectBoneName;         // name of the shell eject bone

simulated function Timer()
{
    local KFWeapon W;
    local KFMonster Target;
    local vector Start, Aim, SwingLoc, SwingDir;
    local bool bDetonate, bSwingHeadshot;

    if ( !IsHitTime() )
        return;

    W = KFWeapon(Weapon);

    // Find the target before the swing, which may kill or gib it
    if ( Weapon.Role == ROLE_Authority && Instigator != none && Instigator.Health > 0
        && !W.bNoHit && W.MagAmmoRemaining > 0 && W.AmmoAmount(0) > 0 )
    {
        Start = Instigator.Location + Instigator.EyePosition();
        Aim = vector(Instigator.GetViewRotation());
        Target = FindTarget(Start, Aim, SwingLoc, SwingDir);
        bDetonate = (Target != none);

        // Judge the swing's headshot before its damage is applied
        if ( bDetonate )
            bSwingHeadshot = Target.IsHeadShot(SwingLoc, SwingDir, MeleeHeadScale);
    }

    Super.Timer();

    if ( bDetonate )
        Detonate(Start, Aim, Target, bSwingHeadshot);
}

function Detonate(vector Start, vector Aim, KFMonster Target, bool bSwingHeadshot)
{
    local Pawn P;
    local vector Origin, Dir;
    local float Dist, Scale;
    local Sound Boom;
    local Pulverizer Gun;
    local rotator AimRot;
    local float BlastDamage, BlastRadius;
    local vector ViewAim, HitLoc, Push;
    local KFMonster Zed;
    local coords Head;
    local bool bHead;

    BlastDamage = ProjectileClass.default.Damage;
    BlastRadius = ProjectileClass.default.DamageRadius;

    // The blast leans with the swing, as in KF2
    Gun = Pulverizer(Weapon);
    AimRot = Instigator.GetViewRotation();
    ViewAim = vector(AimRot);   // the crosshair, before the blast leans
    switch ( Gun.AttackDir )
    {
        case 0: AimRot.Pitch -= 2048; break;
        case 3: AimRot.Pitch += 2048; break;
        case 6: AimRot.Yaw += 5461; break;
        case 7: AimRot.Yaw -= 5461; break;
    }
    Aim = vector(AimRot);

    Gun.HoldFire(BlastRecovery);
    Gun.ClientPlayBlast(Gun.AttackDir, BlastRecovery);

    Origin = Start - Aim * BlastBackOffset;

    Weapon.ConsumeAmmo(0, 1);

    Spawn(class'PulverizerExplosion',,, Start + Aim * 50, rotator(Aim));

    Boom = Sound(DynamicLoadObject(BlastSoundRef, class'Sound', true));
    if ( Boom != none )
        Weapon.PlaySound(Boom, SLOT_None, 2.0,, 500,, false);

    foreach Weapon.VisibleCollidingActors(class'Pawn', P, BlastRadius + 100, Origin)
    {
        if ( P == Instigator || P.Health <= 0 )
            continue;

        Dir = Normal(P.Location - Origin);
        Dist = FMax(VSize(P.Location - Origin) - P.CollisionRadius, 0);

        // The zed that was struck always takes full damage
        if ( P == Target )
            Scale = 1.0;
        else
        {
            if ( Dist >= BlastRadius || (Dir dot Aim) < BlastConeCos )
                continue;
            Scale = 1.0 - Dist / BlastRadius;
        }

        // Headshot if the swing hit the target's head, or the crosshair passes through a head
        Zed = KFMonster(P);
        HitLoc = Start + ViewAim * FMax(((P.Location - Start) dot ViewAim) - P.CollisionRadius * 2, 0);
        bHead = P.IsHeadShot(HitLoc, ViewAim, MeleeHeadScale) || (P == Target && bSwingHeadshot);

        if ( bHead )
        {
            Push = ViewAim;

            // KFMonster tests again with a smaller head, so report the center of the head
            if ( Zed != none )
            {
                Head = Zed.GetBoneCoords(Zed.HeadBone);
                HitLoc = Head.Origin + Head.XAxis * (Zed.HeadHeight * Zed.HeadScale);
            }
        }
        else
        {
            HitLoc = P.Location - Dir * P.CollisionRadius * 0.5;
            Push = Dir;
        }

        P.TakeDamage(BlastDamage * Scale, Instigator, HitLoc, Push * BlastMomentum * Scale,
            class'DamTypePulverizerBlast');
    }
}

simulated function InitEffects()
{
    super.InitEffects();

    // don't even spawn on server
    if ( (Level.NetMode == NM_DedicatedServer) || (AIController(Instigator.Controller) != None) )
		return;
    if ( (ShellEjectClass != None) && ((ShellEjectEmitter == None) || ShellEjectEmitter.bDeleteMe) )
    {
        ShellEjectEmitter = Weapon.Spawn(ShellEjectClass);
        Weapon.AttachToBone(ShellEjectEmitter, ShellEjectBoneName);
    }

    if ( FlashEmitter != None )
        Weapon.AttachToBone(FlashEmitter, KFWeapon(Weapon).FlashBoneName);
}

defaultproperties
{
    bHeavy=true
    HitGrace=0.20
    BlastRecovery=1.2
    ProjectileClass=class'PulverizerBlastInfo'
    BlastConeCos=0.26
    BlastMomentum=50000.0
    BlastBackOffset=5.0
    MeleeHeadScale=1.25
    BlastSoundRef="ST_Sounds_02.Pulverizer.Pulverizer_Explode_M"

    MeleeDamage=300
    weaponRange=90.000000
    WideDamageMinHitAngle=0.8
    FireRate=1.2
    FireAnim="Atk_H_F"
    DamagedelayMin=0.65
    DamagedelayMax=0.75
    hitDamageClass=class'DamTypePulverizer'
    MeleeHitSoundRefs(0)="KF_AxeSnd.Axe_HitFlesh"
    MeleeHitSounds(0)=Sound'KF_AxeSnd.Axe_HitFlesh'
    HitEffectClass=class'AxeHitEffect'
    BotRefireRate=0.850000

	ShellEjectClass=class'PulverizerShellEject'
    ShellEjectBoneName=RW_ShellEjector
}
