// Shared by both swings: directional animations and side-swing damage
class PulverizerMeleeFire extends KFMeleeFire
    abstract;

var bool bHeavy;
var bool bNotifyHit;
var float HitGrace;         // seconds a notify hit stays live after a miss, at normal speed
var float OpenerInterval;   // time given to the first swing of a chain, 0 to use FireRate

// With notifies on, a human player's swing ignores the delay timer. Bots still use it.
simulated function bool IsHitTime()
{
    local Pulverizer W;

    W = Pulverizer(Weapon);
    return bNotifyHit || W == none || !W.bUseAnimNotifies || !Instigator.IsHumanControlled();
}

// Melee hit detection below is adapted from ScrnMeleeFire (ScrnBalance).

// Crosshair trace that passes through our own collision and bullet whip cylinders,
// which otherwise swallow hits on a dedicated server
simulated function Actor MeleeTrace(vector Start, vector End, out vector HitLocation, out array<int> HitPoints)
{
    local Actor A;
    local vector HitNormal, From;
    local array<Actor> Ignored;
    local array<byte> Blocked;
    local int i;

    From = Start;

    for ( i = 0; i < 20; i++ )
    {
        A = Instigator.HitPointTrace(HitLocation, HitNormal, End, HitPoints, From,, 1);

        if ( A == none || !(A == Instigator || A.Base == Instigator || KFBulletWhipAttachment(A) != none) )
            break;

        Blocked[Ignored.Length] = byte(A.bBlockActors);
        Ignored[Ignored.Length] = A;
        A.SetCollision(false);
        From = HitLocation;
        A = none;
    }

    for ( i = 0; i < Ignored.Length; i++ )
    {
        if ( Ignored[i] != none )
            Ignored[i].SetCollision(true, Blocked[i] != 0);
    }

    if ( A != none && A.IsA('ExtendedZCollision') )
        A = A.Base;

    return A;
}

// Would the sweep reach this pawn? Also returns where it lands and in which direction.
simulated function bool InSwingArc(Pawn Victim, vector Start, bool bAlign, float AlignZ,
    out vector HitPoint, out vector Dir, out float Angle)
{
    local vector End;

    End = Victim.Location;

    // Level the sweep with whatever the crosshair hit, otherwise aim high on the body
    if ( bAlign )
        End.Z = AlignZ;
    else
        End.Z += 0.7 * Victim.CollisionHeight;

    if ( VSizeSquared(End - Start) > (Victim.CollisionRadius + 1.1 * weaponRange) ** 2 )
        return false;

    Dir = Normal(End - Start);
    Angle = vector(Instigator.GetViewRotation()) dot Dir;
    HitPoint = End - Dir * Victim.CollisionRadius;

    return Angle >= WideDamageMinHitAngle;
}

// A living zed under the crosshair, or failing that one inside the swing arc
simulated function KFMonster FindTarget(vector Start, vector Aim, out vector SwingLoc, out vector SwingDir)
{
    local Actor A;
    local KFMonster M;
    local vector HitLocation;
    local array<int> HitPoints;
    local float Angle;

    A = MeleeTrace(Start, Start + Aim * weaponRange, HitLocation, HitPoints);

    M = KFMonster(A);
    if ( M != none && M.Health > 0 )
    {
        SwingLoc = HitLocation;
        SwingDir = Aim;
        return M;
    }

    if ( WideDamageMinHitAngle <= 0 )
        return none;

    foreach Weapon.VisibleCollidingActors(class'KFMonster', M, weaponRange * 2, Start)
    {
        if ( M.Health > 0 && InSwingArc(M, Start, A != none, HitLocation.Z, SwingLoc, SwingDir, Angle) )
            return M;
    }

    return none;
}

// Is there anything for the swing to hit right now? Walls don't count.
simulated function bool HasContact()
{
    local vector Start, Aim, SwingLoc, SwingDir, HitLocation;
    local array<int> HitPoints;

    Start = Instigator.Location + Instigator.EyePosition();
    Aim = vector(Instigator.GetViewRotation());

    if ( FindTarget(Start, Aim, SwingLoc, SwingDir) != none )
        return true;

    // Doors and glass
    return Mover(MeleeTrace(Start, Start + Aim * weaponRange, HitLocation, HitPoints)) != none;
}

// The swinging player hears it from their own game, everyone else from the server
simulated function PlayHitSound()
{
    local Sound Smack;

    if ( MeleeHitSounds.Length == 0 )
        return;

    Smack = MeleeHitSounds[Rand(MeleeHitSounds.Length)];

    if ( Instigator.IsLocallyControlled() )
        Weapon.PlaySound(Smack, SLOT_None, MeleeHitVolume,,,, false);
    else
        Weapon.PlayOwnedSound(Smack, SLOT_None, MeleeHitVolume,,,, false);
}

// Replaces KFMeleeFire.Timer: the direct hit first, then the sweep
simulated function SwingDamage()
{
    local KFMeleeGun Gun;
    local Actor HitActor;
    local Pawn Victim;
    local KFMonster Zed;
    local KFPawn Human;
    local vector Start, Aim, HitLocation, HitPoint, Dir;
    local array<int> HitPoints;
    local float Angle;
    local int Damage;
    local bool bHitSomething, bBackStab;

    Gun = KFMeleeGun(Weapon);
    if ( Gun == none || Gun.bNoHit )
        return;

    Start = Instigator.Location + Instigator.EyePosition();

    // Bots aim straight at their enemy
    if ( Instigator.Controller != none && !Instigator.Controller.bIsPlayer && Instigator.Controller.Enemy != none )
        Aim = Normal(Instigator.Controller.Enemy.Location - Start);
    else
        Aim = vector(Instigator.GetViewRotation());

    HitActor = MeleeTrace(Start, Start + Aim * weaponRange, HitLocation, HitPoints);

    if ( HitActor != none )
    {
        bHitSomething = true;
        ImpactShakeView();
        Victim = Pawn(HitActor);
        Zed = KFMonster(Victim);
        Human = KFPawn(Victim);

        if ( Victim != none && Gun.BloodyMaterial != none )
        {
            Weapon.Skins[Gun.BloodSkinSwitchArray] = Gun.BloodyMaterial;
            Weapon.Texture = Weapon.default.Texture;
        }
    }

    // A client deals no damage, it only plays one hit sound per swing
    if ( Level.NetMode == NM_Client )
    {
        if ( KFMonster(HitActor) != none || (KFPawn(HitActor) != none && HitPoints.Length > 0) )
        {
            PlayHitSound();
            return;
        }

        if ( WideDamageMinHitAngle <= 0 )
            return;

        foreach Weapon.VisibleCollidingActors(class'Pawn', Victim, weaponRange * 2, Start)
        {
            if ( Victim != Instigator && Victim.Health > 0
                && InSwingArc(Victim, Start, bHitSomething, HitLocation.Z, HitPoint, Dir, Angle) )
            {
                PlayHitSound();
                break;
            }
        }
        return;
    }

    if ( HitActor != none )
    {
        Damage = MeleeDamage;
        bBackStab = Victim != none
            && (Normal(Victim.Location - Instigator.Location) dot vector(Victim.Rotation)) > 0;
        if ( bBackStab )
            Damage *= 2;

        if ( Zed != none )
        {
            Zed.bBackstabbed = bBackStab;
            Zed.TakeDamage(Damage, Instigator, HitLocation, Aim, hitDamageClass);
            PlayHitSound();

            if ( Zed != none && Zed.Health > 0 && Zed.Mass <= Instigator.Mass
                && VSizeSquared(Instigator.Velocity) > 90000 )
                Zed.FlipOver();
        }
        else if ( Human != none )
        {
            // Passed just by a teammate: leave them to the sweep
            if ( HitPoints.Length == 0 )
                HitActor = none;
            else
            {
                Human.ProcessLocationalDamage(Damage, Instigator, HitLocation, Aim, hitDamageClass, HitPoints);
                PlayHitSound();
            }
        }
        else
        {
            HitActor.TakeDamage(Damage, Instigator, HitLocation, Aim, hitDamageClass);
            Spawn(HitEffectClass,,, HitLocation, rotator(HitLocation - Start));
        }
    }

    if ( WideDamageMinHitAngle <= 0 )
        return;

    foreach Weapon.VisibleCollidingActors(class'Pawn', Victim, weaponRange * 2, Start)
    {
        if ( Victim == HitActor || Victim == Instigator || Victim.Health <= 0 )
            continue;

        if ( !InSwingArc(Victim, Start, bHitSomething, HitLocation.Z, HitPoint, Dir, Angle) )
            continue;

        Zed = KFMonster(Victim);
        if ( Zed != none )
            Zed.bBackstabbed = (Normal(Victim.Location - Instigator.Location) dot vector(Victim.Rotation)) > 0;

        Victim.TakeDamage(MeleeDamage * Angle, Instigator, HitPoint, Dir, hitDamageClass);
        PlayHitSound();
    }
}

simulated function SwingHit()
{
    bNotifyHit = true;
    Timer();
    bNotifyHit = false;
}

simulated event ModeDoFire()
{
    local Pulverizer W;
    local float Tween;
    local bool bCombo;

    if ( !AllowFire() )
        return;

    W = Pulverizer(Weapon);

    if ( W != none )
        bCombo = W.AdvanceChain(bHeavy);

    // The owning player picks the direction (the server does it for bots)
    if ( W != none && (Instigator.IsLocallyControlled() || !Instigator.IsHumanControlled()) )
    {
        FireAnim = W.BeginAttack(bHeavy, bCombo, Tween);
        TweenTime = Tween;
    }

    if ( W != none )
    {
        W.SwingMode = ThisModeNum;
        W.LastSwingTime = Level.TimeSeconds;
    }

    Super.ModeDoFire();

    // Let the opening animation finish before the combo starts
    if ( !bCombo && OpenerInterval > 0 )
        NextFireTime += (OpenerInterval - default.FireRate) / GetFireSpeed();

    // A heavy swing never leads into a combo
    if ( W != none )
    {
        if ( bHeavy )
            W.ComboDeadline = 0;
        else
            W.ComboDeadline = NextFireTime + 0.2;
    }
}

// Horizontal swings do 75% damage, roughly as in KF2
simulated function Timer()
{
    local int FullDamage;

    if ( !IsHitTime() )
        return;

    FullDamage = MeleeDamage;

    if ( Pulverizer(Weapon) != none && Pulverizer(Weapon).AttackDir >= 6 )
        MeleeDamage = FullDamage * 1.0;

    SwingDamage();

    MeleeDamage = FullDamage;
}

defaultproperties
{
    FireLoopAnim=
    PreFireAnim=
    FireEndAnim=
    FireAnimRate=1.000000
}
