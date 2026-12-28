class MosinNagant extends KFWeapon;

#exec OBJ LOAD FILE=KF2_Weapons.ukx

// --- Stripper clip reload ---------------------------------------------------
// Index = rounds being loaded - 1:  [0] Reload_1 (4 left) ... [4] Reload_5 (empty)
var() name  ReloadAnimNames[5];
var() float ReloadAnimLength[5];     // Seconds at rate 1.0 until firing unlocks. Can be shorter than the anim: the rest plays out
var() float ClipInsertTime[5];       // Seconds into each anim when the clip goes in. The mag fills here.
var() array<name> BulletBones;       // Rounds on the stripper clip, TOP to BOTTOM (RW_Shell1..5). The bottom ones go in first
var int     ClientReloadAnimIndex;   // Client: anim index the server told us to play (rounds loaded = index + 1)
var int     ReloadAnimIndex;         // Server only: which anim this reload is using
var bool    bClipInserted;           // Server only: the mag is already full, waiting for the anim to finish

replication
{
    // Retail KFWeapon already replicates ReloadMeNow, ClientFinishReloading,
    // ServerInterruptReload and ClientInterruptReload. Only the new call is listed.
    reliable if (Role == ROLE_Authority)
        ClientPlayReload;
}

// --- Idle fidgets (Guncheck) -----------------------------------------------
var() array<name> IdleFidgetAnims;   // Pool of idle anims, one is picked at random each time
var() float FidgetAnimRate;          // Play rate of the fidget anims
var() float FidgetTweenTime;         // Blend time into the fidget anim
var() float FidgetMinDelay;          // Minimum seconds between fidgets
var() float FidgetRandDelay;         // Extra random seconds added on top of FidgetMinDelay
var float LastFidgitTime;            // Level.TimeSeconds after which the next fidget may play
var int   LastFidgetIndex;           // Last fidget played, so the same one isn't picked twice in a row

simulated function BringUp(optional Weapon PrevWeapon)
{
	local KFPlayerController Player;

	// Hint check
	Player = KFPlayerController(Instigator.Controller);

	if ( Player != none && ClientGrenadeState != GN_BringUp )
	{
		Player.CheckForHint(15);
		bShowPullOutHint = true;
	}
	bClipInserted = false;
	HideBullet();
	ScheduleNextFidget();
	super.BringUp(PrevWeapon);
     if ( Instigator.IsLocallyControlled() && ((Mesh!=None) && SelectAnim == 'Ready' && HasAnim('Select')) ) // At this point, go back to the standard Select anim
     {
         SelectAnim = 'Select';
         BringUpTime = 0.5;
     }
}

// ---------------------------------------------------------------------------
//  Idle fidgets (Guncheck_v1..v3)
// ---------------------------------------------------------------------------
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

// ---------------------------------------------------------------------------
//  Reload speed helpers (perk modifier)
// ---------------------------------------------------------------------------
simulated function float GetReloadMultiplier()
{
    local KFPlayerReplicationInfo KFPRI;

    if (Instigator != none)
        KFPRI = KFPlayerReplicationInfo(Instigator.PlayerReplicationInfo);

    if (KFPRI != none && KFPRI.ClientVeteranSkill != none)
        return KFPRI.ClientVeteranSkill.Static.GetReloadSpeedModifier(KFPRI, self);

    return 1.0;
}

// Times get divided by the multiplier...
simulated function float NewReloadRate(float Rate)
{
    return Rate / GetReloadMultiplier();
}

// ...anim rates get multiplied by it
simulated function float ReloadAnimRateMod(float Rate)
{
    return Rate * GetReloadMultiplier();
}

// ---------------------------------------------------------------------------
//  Stripper clip reload
//
//    ReloadMeNow (server) --> ClientPlayReload(anim index) --> client plays Reload_N
//         |
//         +-- ClipInsertTime: AddReloadedAmmo() fills the mag to max (server)
//         |
//         +-- ReloadAnimLength: ActuallyFinishReloading() unlocks firing (server + client). The anim is
//             NOT cut there, whatever is left of it plays out unless the player fires.
//
//  Firing is blocked for the whole reload. Switching weapons is allowed at any time: before the
//  clip is in nothing is loaded, after it the mag is already full and only the rest of the anim
//  is lost.
//
//  High ping: the server picks the anim from ITS mag count and tells the client which one to play,
//  so the client never depends on MagAmmoRemaining having replicated. The server times the
//  insertion itself. The client's anim starts half a round trip later than the server's timer, and
//  so do the ammo update and the finish RPC, so everything lines up on the client's screen.
// ---------------------------------------------------------------------------

// Server only: which anim to use. Based on how many rounds will really go in, so a nearly empty
// reserve picks the matching shorter anim.
function int GetReloadAnimIndex()
{
    local int Rounds;

    UpdateMagCapacity(Instigator.PlayerReplicationInfo);

    Rounds = Min(MagCapacity, AmmoAmount(0)) - MagAmmoRemaining;

    return Clamp(Rounds, 1, 5) - 1;
}

exec function ReloadMeNow()
{
    if (!AllowReload())
        return;

    if (bHasAimingMode && bAimingRifle)
    {
        FireMode[1].bIsFiring = False;

        ZoomOut(false);
        if (Role < ROLE_Authority)
            ServerZoomOut(false);
    }

    ReloadAnimIndex = GetReloadAnimIndex();

    bIsReloading = true;
    bClipInserted = false;
    bReloadEffectDone = false;
    bDoSingleReload = false;
    NumLoadedThisReload = 0;

    // Time until the clip is in
    ReloadTimer = Level.TimeSeconds;
    ReloadRate = NewReloadRate(ClipInsertTime[ReloadAnimIndex]);

    ClientPlayReload(ReloadAnimIndex);
    Instigator.SetAnimAction(WeaponReloadAnim);

    if (Level.Game.NumPlayers > 1 && KFGameType(Level.Game).bWaveInProgress && KFPlayerController(Instigator.Controller) != none &&
        Level.TimeSeconds - KFPlayerController(Instigator.Controller).LastReloadMessageTime > KFPlayerController(Instigator.Controller).ReloadMessageDelay)
    {
        KFPlayerController(Instigator.Controller).Speech('AUTO', 2, "");
        KFPlayerController(Instigator.Controller).LastReloadMessageTime = Level.TimeSeconds;
    }
}

// Server -> owning client (runs locally on listen/standalone). Replaces the base ClientReload.
simulated function ClientPlayReload(int AnimIndex)
{
    // High ping: this can arrive after the player already started switching away.
    // Don't touch a weapon that is on its way out.
    if (ClientState == WS_PutDown || ClientState == WS_Hidden)
        return;

    if (bHasAimingMode && bAimingRifle)
    {
        FireMode[1].bIsFiring = False;

        ZoomOut(false);
        if (Role < ROLE_Authority)
            ServerZoomOut(false);
    }

    ClientReloadAnimIndex = Clamp(AnimIndex, 0, 4);

    bIsReloading = true;
    ShowBullet();
    PlayAnim(ReloadAnimNames[ClientReloadAnimIndex], ReloadAnimRateMod(ReloadAnimRate), 0.1);
}

// ---------------------------------------------------------------------------
//  Stripper clip rounds (BulletBones, RW_Shell1 top .. RW_Shell5 bottom)
//
//  - Start of a reload: all rounds shown (the full clip).
//  - Mag updated: the rounds that went in are hidden, they'd clip through the magazine. Rounds
//    go in from the bottom, so loading N rounds hides the bottom N bones. Reload_5 (empty mag)
//    hides all five, loading just one hides only RW_Shell5 and leaves Shell1-4 on the clip.
//  - Firing unlocked / BringUp: everything hidden, the clip is gone at idle.
//
//  HideBullet / ShowBullet are plain functions so an anim notify can call them by name too.
// ---------------------------------------------------------------------------
simulated function HideBullet()
{
    local int i;

    if (Level.NetMode == NM_DedicatedServer)
        return;

    for (i = 0; i < BulletBones.Length; i++)
        SetBoneScale(i + 1, 0.001, BulletBones[i]);     // one slot per bone
}

simulated function ShowBullet()
{
    local int i;

    if (Level.NetMode == NM_DedicatedServer)
        return;

    for (i = 0; i < BulletBones.Length; i++)
        SetBoneScale(i + 1, 1.0, BulletBones[i]);
}

// Hide the bottom Rounds bones, the ones that just went into the mag
simulated function HideInsertedBullets(int Rounds)
{
    local int i;

    if (Level.NetMode == NM_DedicatedServer)
        return;

    for (i = Max(BulletBones.Length - Rounds, 0); i < BulletBones.Length; i++)
        SetBoneScale(i + 1, 0.001, BulletBones[i]);
}

// Server -> owning client right after AddReloadedAmmo, i.e. exactly when the mag is updated
// (runs locally on listen/standalone). It's timed by the server like the ammo, so it stays in
// step with the anim at high ping.
simulated function ClientForceKFAmmoUpdate(int NewMagAmmoRemaining, int TotalAmmoRemaining)
{
    Super.ClientForceKFAmmoUpdate(NewMagAmmoRemaining, TotalAmmoRemaining);

    if (bIsReloading)
        HideInsertedBullets(ClientReloadAnimIndex + 1);
}

// No firing while the reload anim plays. (KFFire.AllowFire checks bIsReloading too, this just
// makes sure it holds whatever the fire class does.)
simulated function bool StartFire(int Mode)
{
    if (bIsReloading)
        return false;

    return Super.StartFire(Mode);
}

simulated function ClientFinishReloading()
{
    // Already interrupted locally (weapon switch): a late finish RPC must not touch the put down anim
    if (!bIsReloading)
        return;

    // Firing is allowed again from here, but there is no PlayIdle() like the base version does:
    // the last part of the anim is just the rifle settling back to idle, so let it play out. If the
    // player fires, the fire anim takes over. When the reload anim ends, AnimEnd goes to idle.
    bIsReloading = false;
    HideBullet();
    ScheduleNextFidget();

    if (Instigator.PendingWeapon != none && Instigator.PendingWeapon != self)
        Instigator.Controller.ClientSwitchToBestWeapon();
}

// ---------------------------------------------------------------------------
//  Interrupting. Retail InterruptReload is called when you fire, aim or switch weapons. Here only
//  switching may interrupt, so the base one does nothing and PutDown does it explicitly.
// ---------------------------------------------------------------------------
simulated function bool InterruptReload()
{
    return false;
}

simulated function ForceInterruptReload()
{
    ServerInterruptReload();

    if (Level.NetMode != NM_StandAlone && (Level.NetMode != NM_ListenServer || !Instigator.IsLocallyControlled()))
        ClientInterruptReload();
}

simulated function bool PutDown()
{
    if (bIsReloading)
        ForceInterruptReload();

    return Super.PutDown();
}

simulated function ServerInterruptReload()
{
    if (!bIsReloading)
        return;

    bDoSingleReload = false;
    bIsReloading = false;
    bReloadEffectDone = false;
    bClipInserted = false;
}

simulated function ClientInterruptReload()
{
    if (!bIsReloading)
        return;

    bIsReloading = false;
}

// ---------------------------------------------------------------------------
//  The reload state machine (server side)
//
//    ReloadMeNow --> wait ClipInsertTime --> AddReloadedAmmo (mag full) --> wait for the rest of
//    the anim --> ActuallyFinishReloading (firing allowed again)
// ---------------------------------------------------------------------------
simulated function WeaponTick(float dt)
{
    local float LastSeenSeconds;

    if (bHasAimingMode)
    {
        if (bForceLeaveIronsights)
        {
            if (bAimingRifle)
            {
                ZoomOut(true);

                if (Role < ROLE_Authority)
                    ServerZoomOut(false);
            }

            bForceLeaveIronsights = false;
        }

        if (ForceZoomOutTime > 0)
        {
            if (bAimingRifle)
            {
                if (Level.TimeSeconds - ForceZoomOutTime > 0)
                {
                    ForceZoomOutTime = 0;

                    ZoomOut(true);

                    if (Role < ROLE_Authority)
                        ServerZoomOut(false);
                }
            }
            else
            {
                ForceZoomOutTime = 0;
            }
        }
    }

    if ((Level.NetMode == NM_Client) || Instigator == None || KFFriendlyAI(Instigator.Controller) == none && Instigator.PlayerReplicationInfo == None)
        return;

    // Turn the torch off on death / battery expenditure
    if (FlashLight != none)
    {
        AdjustLightGraphic();

        if (FlashLight.bHasLight)
        {
            if (Instigator.Health <= 0 || KFHumanPawn(Instigator).TorchBatteryLife <= 0 || Instigator.PendingWeapon != none)
            {
                KFHumanPawn(Instigator).bTorchOn = false;
                ServerSpawnLight();
            }
        }
    }

    UpdateMagCapacity(Instigator.PlayerReplicationInfo);

    if (!bIsReloading)
    {
        if (!Instigator.IsHumanControlled())
        {
            LastSeenSeconds = Level.TimeSeconds - Instigator.Controller.LastSeenTime;
            if (MagAmmoRemaining == 0 || ((LastSeenSeconds >= 5 || LastSeenSeconds > MagAmmoRemaining) && MagAmmoRemaining < MagCapacity))
                ReloadMeNow();
        }
    }
    else if ((Level.TimeSeconds - ReloadTimer) >= ReloadRate)
    {
        if (bClipInserted)
        {
            // Rest of the anim is done
            bClipInserted = false;
            ActuallyFinishReloading();
            return;
        }

        // The clip is in: fill the mag to max
        AddReloadedAmmo();
        NumLoadedThisReload++;
        bClipInserted = true;

        // Carry on from the exact insertion time so the total stays ReloadAnimLength / multiplier
        ReloadTimer = ReloadTimer + ReloadRate;
        ReloadRate = NewReloadRate(FMax(ReloadAnimLength[ReloadAnimIndex] - ClipInsertTime[ReloadAnimIndex], 0.0));
    }
}

defaultproperties
{
     // --- Reload (stripper clip) --------------------------------------------
     MagCapacity=5
     bHoldToReload=True
     WeaponReloadAnim=Reload_M14
     ReloadAnimRate=1.0
     // Times in seconds at rate 1.0. The anims are 3.14 long, firing unlocks at 2.5 and the last bit
     // (settling to idle) plays out on its own.
     //   ClipInsertTime   = when the clip goes in, the mag fills here
     //   ReloadAnimLength = when firing unlocks
     ReloadAnimNames(0)="Reload_1"          // 4 left
     ReloadAnimNames(1)="Reload_2"          // 3 left
     ReloadAnimNames(2)="Reload_3"          // 2 left
     ReloadAnimNames(3)="Reload_4"          // 1 left
     ReloadAnimNames(4)="Reload_5"          // empty
     ClipInsertTime(0)=2.16 //1.8 1.4 Frame 130
     ClipInsertTime(1)=2.16 //1.8 1.4
     ClipInsertTime(2)=2.16 //1.8 1.4
     ClipInsertTime(3)=2.16 //1.8 1.4
     ClipInsertTime(4)=2.16 //1.8 1.4
     ReloadAnimLength(0)=3.58 //3.15 2.55 Frame 225
     ReloadAnimLength(1)=3.58 //3.15 2.55
     ReloadAnimLength(2)=3.58 //3.15 2.55
     ReloadAnimLength(3)=3.58 //3.15 2.55
     ReloadAnimLength(4)=3.58 //3.15 2.55

     BulletBones(0)="RW_Shell1"            // top
     BulletBones(1)="RW_Shell2"
     BulletBones(2)="RW_Shell3"
     BulletBones(3)="RW_Shell4"
     BulletBones(4)="RW_Shell5"            // bottom, goes in first

     // --- Idle fidgets ------------------------------------------------------
     IdleFidgetAnims(0)="Guncheck_v1"
     IdleFidgetAnims(1)="Guncheck_v2"
     FidgetAnimRate=1.0
     FidgetTweenTime=0.15
     FidgetMinDelay=15.0
     FidgetRandDelay=45.0
     LastFidgetIndex=-1

     // --- Weapon ------------------------------------------------------------
     bModeZeroCanDryFire=True
     FlashBoneName="BarrelCenter"
     bHasAimingMode=True
     IdleAimAnim=Idle_Iron
     PlayerViewOffset=(X=15.0,Y=20,Z=-10.0)
     DisplayFOV=60.000000
     StandardDisplayFOV=60.000000
     PlayerIronSightFOV=55 // Fov of the World in ADS
     ZoomedDisplayFOV=45 // Fov of the GUN in ADS
     ZoomInRotation=(Pitch=-910,Yaw=0,Roll=2910)
     AttachmentClass=Class'KF2Weapons.MosinNagantAttachment'
     MeshRef="KF2_Weapons.Mosin_1st"
     Mesh=SkeletalMesh'KF2_Weapons.Mosin_1st'
     SleeveNum=0
     SkinRefs(1)="KF2_Weapons.Mosin.Mosin_cmb"
     Skins(1)=Combiner'KF2_Weapons.Mosin.Mosin_cmb'
     SelectSoundRef="KF_RifleSnd.Rifle_Select"
     FireModeClass(0)=class'KF2Weapons.MosinNagantFire'
     FireModeClass(1)=class'KF2Weapons.MosinNagantFireB'
     SelectAnim="Ready"
     SelectAnimRate=1.0
     BringUpTime=1.2
     PutDownAnim="PutDown"
     PutDownTime=0.5
     PutDownAnimRate=1.0
     PickupClass=class'MosinNagantPickup'
     ItemName="Mosin Nagant"
     InventoryGroup=4
     GroupOffset=3
     Weight=8 //7 KF2
     Priority=200
     Description="This five-shot, bolt-action, internal magazine-fed rifle comes with the bayonet attachment."

     // --- Icons ---
     TraderInfoTexture=texture'KF2_Weapons.Mosin.Mosin_Trader'
     HudImage=texture'KF2_Weapons.Mosin.Mosin_Unselect'
     SelectedHudImage=texture'KF2_Weapons.Mosin.Mosin_Select'
     HudImageRef="KF2_Weapons.Mosin.Mosin_Unselect"
     SelectedHudImageRef="KF2_Weapons.Mosin.Mosin_Select"
}
