// Fidgit
class KFWeap_Base extends KFWeapon;

// --- Idle fidgets (Guncheck) -----------------------------------------------
var() array<name> IdleFidgetAnims;   // Pool of idle anims, one is picked at random each time
var() float FidgetAnimRate;          // Play rate of the fidget anims
var() float FidgetTweenTime;         // Blend time into the fidget anim
var() float FidgetMinDelay;          // Minimum seconds between fidgets
var() float FidgetRandDelay;         // Extra random seconds added on top of FidgetMinDelay
var float LastFidgitTime;            // Level.TimeSeconds after which the next fidget may play
var int   LastFidgetIndex;           // Last fidget played, so the same one isn't picked twice in a row
// --- Scrn ShortReload +1 -----------------------------------------------
var() name    ReloadShortAnim;
var() float   ReloadShortRate;
var transient bool  bShortReload;

// copy-pasted to add (MagCapacity+1)
simulated function bool AllowReload()
{
    UpdateMagCapacity(Instigator.PlayerReplicationInfo);

    if( !Instigator.IsHumanControlled() ) {
        return !bIsReloading && MagAmmoRemaining <= MagCapacity && AmmoAmount(0) > MagAmmoRemaining;
    }

    return !( FireMode[0].IsFiring() || FireMode[1].IsFiring() || bIsReloading || ClientState == WS_BringUp
            || MagAmmoRemaining >= MagCapacity + 1 || AmmoAmount(0) <= MagAmmoRemaining
            || (FireMode[0].NextFireTime - Level.TimeSeconds) > 0.1 );
}

exec function ReloadMeNow()
{
    local float ReloadMulti;
    
    if(!AllowReload())
        return;
    if ( bHasAimingMode && bAimingRifle )
    {
        FireMode[1].bIsFiring = False;

        ZoomOut(false);
        if( Role < ROLE_Authority)
            ServerZoomOut(false);
    }
    
    if ( KFPlayerReplicationInfo(Instigator.PlayerReplicationInfo) != none && KFPlayerReplicationInfo(Instigator.PlayerReplicationInfo).ClientVeteranSkill != none )
        ReloadMulti = KFPlayerReplicationInfo(Instigator.PlayerReplicationInfo).ClientVeteranSkill.Static.GetReloadSpeedModifier(KFPlayerReplicationInfo(Instigator.PlayerReplicationInfo), self);
    else
        ReloadMulti = 1.0;
        
    bIsReloading = true;
    ReloadTimer = Level.TimeSeconds;
    bShortReload = MagAmmoRemaining > 0;
    if ( bShortReload )
        ReloadRate = Default.ReloadShortRate / ReloadMulti;
    else
        ReloadRate = Default.ReloadRate / ReloadMulti;
        
    if( bHoldToReload )
    {
        NumLoadedThisReload = 0;
    }
    ClientReload();
    Instigator.SetAnimAction(WeaponReloadAnim);
    if ( Level.Game.NumPlayers > 1 && KFGameType(Level.Game).bWaveInProgress && KFPlayerController(Instigator.Controller) != none &&
        Level.TimeSeconds - KFPlayerController(Instigator.Controller).LastReloadMessageTime > KFPlayerController(Instigator.Controller).ReloadMessageDelay )
    {
        KFPlayerController(Instigator.Controller).Speech('AUTO', 2, "");
        KFPlayerController(Instigator.Controller).LastReloadMessageTime = Level.TimeSeconds;
    }
}

simulated function ClientReload()
{
    local float ReloadMulti;
    if ( bHasAimingMode && bAimingRifle )
    {
        FireMode[1].bIsFiring = False;

        ZoomOut(false);
        if( Role < ROLE_Authority)
            ServerZoomOut(false);
    }
    
    if ( KFPlayerReplicationInfo(Instigator.PlayerReplicationInfo) != none && KFPlayerReplicationInfo(Instigator.PlayerReplicationInfo).ClientVeteranSkill != none )
        ReloadMulti = KFPlayerReplicationInfo(Instigator.PlayerReplicationInfo).ClientVeteranSkill.Static.GetReloadSpeedModifier(KFPlayerReplicationInfo(Instigator.PlayerReplicationInfo), self);
    else
        ReloadMulti = 1.0;
        
    bIsReloading = true;
    if (MagAmmoRemaining <= 0)
    {
        PlayAnim(ReloadAnim, ReloadAnimRate*ReloadMulti, 0.1);
    }
    else if (MagAmmoRemaining >= 1)
    {
        PlayAnim(ReloadShortAnim, ReloadAnimRate*ReloadMulti, 0.1);
    }
}

function AddReloadedAmmo()
{
    local int a;
    
    UpdateMagCapacity(Instigator.PlayerReplicationInfo);

    a = MagCapacity;
    if ( bShortReload )
        a++; // 1 bullet already bolted
    
    if ( AmmoAmount(0) >= a )
        MagAmmoRemaining = a;
    else
        MagAmmoRemaining = AmmoAmount(0);

    if ( PlayerController(Instigator.Controller) != none && KFSteamStatsAndAchievements(PlayerController(Instigator.Controller).SteamStatsAndAchievements) != none )
    {
        KFSteamStatsAndAchievements(PlayerController(Instigator.Controller).SteamStatsAndAchievements).OnWeaponReloaded();
    }
}

// ---------------------------------------------------------------------------
//  Idle fidgets (Guncheck_v1..v3)
// ---------------------------------------------------------------------------

simulated function BringUp(optional Weapon PrevWeapon)
{
	ScheduleNextFidget();
	super.BringUp(PrevWeapon);
}

simulated function ScheduleNextFidget()
{
    LastFidgitTime = Level.TimeSeconds + FidgetMinDelay + FRand() * FidgetRandDelay;
}

// Is this one of the anims in IdleFidgetAnims?
simulated function bool IsFidgetAnim(name TestAnim)
{
    local int i;

    for (i = 0; i < IdleFidgetAnims.Length; i++)
    {
        if (IdleFidgetAnims[i] == TestAnim)
            return true;
    }
    return false;
}

// Random pick from the array. Skips anims the mesh doesn't have, and avoids repeating the last
// one unless it's the only valid choice. Returns 'None' if nothing is usable.
simulated function name PickFidgetAnim()
{
    local int Num, Idx, Tries, Pass;

    Num = IdleFidgetAnims.Length;
    if (Num == 0)
        return 'None';

    for (Pass = 0; Pass < 2; Pass++)
    {
        Idx = Rand(Num);

        for (Tries = 0; Tries < Num; Tries++)
        {
            // Pass 0 refuses a repeat, pass 1 accepts anything valid
            if (HasAnim(IdleFidgetAnims[Idx]) && (Pass == 1 || Num == 1 || Idx != LastFidgetIndex))
            {
                LastFidgetIndex = Idx;
                return IdleFidgetAnims[Idx];
            }
            Idx = (Idx + 1) % Num;
        }
    }
    return 'None';
}

simulated function PlayIdle()
{
    local name FidgetAnim;

    Super.PlayIdle();   // loops IdleAnim, or IdleAimAnim when aiming

    if (Level.NetMode == NM_DedicatedServer)
        return;

    // Only fidget when standing idle, never while aiming / reloading / firing
    if (ClientState == WS_ReadyToFire && !bIsReloading && !bAimingRifle
        && !FireMode[0].bIsFiring && LastFidgitTime < Level.TimeSeconds)
    {
        ScheduleNextFidget();

        FidgetAnim = PickFidgetAnim();
        if (FidgetAnim != 'None')
            PlayAnim(FidgetAnim, FidgetAnimRate, FidgetTweenTime);
    }
}

// Retail only swaps to the iron idle when the current anim is IdleAnim (OnZoomInFinished), so a
// fidget that is playing when you aim would keep going. Cut it as soon as we start zooming in.
simulated function ZoomIn(bool bAnimateTransition)
{
    local name CurAnim;
    local float CurFrame, CurRate;

    Super.ZoomIn(bAnimateTransition);

    if (bAimingRifle && ClientState == WS_ReadyToFire && !bIsReloading)
    {
        GetAnimParams(0, CurAnim, CurFrame, CurRate);

        if (IsFidgetAnim(CurAnim))
            PlayIdle();     // bAimingRifle is true now, so this loops IdleAimAnim (no new fidget)
    }
}

// no PlayIdle() here, so the rest of the reload anim plays out after the
// ammo is in. Firing takes over from it, and AnimEnd goes to idle when it finishes.
simulated function ClientFinishReloading()
{
    // A late server call after switching away must not touch the put down anim
    if ( !bIsReloading )
        return;

    bIsReloading = false;
    ScheduleNextFidget();

    if ( Instigator.PendingWeapon != none && Instigator.PendingWeapon != self )
        Instigator.Controller.ClientSwitchToBestWeapon();
}

defaultproperties
{
     // --- Idle fidgets ------------------------------------------------------
     IdleFidgetAnims(0)="Guncheck_v1"
     FidgetAnimRate=1.0
     FidgetTweenTime=0.15
     FidgetMinDelay=15.0
     FidgetRandDelay=45.0
     LastFidgetIndex=-1

     // --- Weapon ------------------------------------------------------
     bModeZeroCanDryFire=True
     FlashBoneName="tip"
     BobDamping=6.000000
}
