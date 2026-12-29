class SPX464CF extends Winchester;

#exec OBJ LOAD FILE=KF2_Weapons.ukx
#exec OBJ LOAD FILE=..\textures\ScopeShaders.utx

var() float ReloadStartRate;         // Length of ReloadStartAnim (mag has ammo)
var() float ReloadStartChamberRate;  // Length of ReloadStartChamberAnim (mag empty)
var() float ReloadEndRate;           // Length of ReloadEndAnim
var() name  ReloadStartAnim;
var() name  ReloadStartChamberAnim;
var() name  ReloadEndAnim;
var() float NextShellRate;           // Wait after a shell is inserted before the next loop starts
var bool bGotoNextShell;             // Server only: next tick should start a loop anim (or finish)
var bool bFinishReload;              // End anim is playing (server + owning client)
var bool bChamberPending;            // Server only: the chamber-start anim still has to add its shell

// --- Idle fidgets (Guncheck) -----------------------------------------------
var() array<name> IdleFidgetAnims;   // Pool of idle anims, one is picked at random each time
var() float FidgetAnimRate;          // Play rate of the fidget anims
var() float FidgetTweenTime;         // Blend time into the fidget anim
var() float FidgetMinDelay;          // Minimum seconds between fidgets
var() float FidgetRandDelay;         // Extra random seconds added on top of FidgetMinDelay
var float LastFidgitTime;            // Level.TimeSeconds after which the next fidget may play
var int   LastFidgetIndex;           // Last fidget played, so the same one isn't picked twice in a row

// --- 3D scope (2x, model scope only) -----------------------------------------
var() int   LenseMaterialID;         // Skins[] slot of the scope lens
var() float scopePortalFOV;          // FOV the scope portal renders at (smaller = more zoom). 2x
var() float scopePortalFOVHigh;      // Same, for the "high detail" setting (1024 portal)

var ScriptedTexture ScopeScriptedTexture;   // Live view through the scope
var Combiner        ScriptedScopeCombiner;  // Reticle * live view, alpha from the mask
var Combiner        ScopeGlowCombiner;      // (scene * lens) + lens colour weighted by its alpha, so the dot/outline glow
var Shader          ScopeScriptedShader;    // What actually goes on the lens skin
var bool            bInitializedScope;

var Texture ScopeLensTex;            // Wep_1stP_Kobra_Lens_D2 (DXT3 512x512): RGB = lens, alpha = glow mask
var string  ScopeLensTexRef;

replication
{
    // Retail KFWeapon already replicates ReloadMeNow, ClientFinishReloading,
    // ServerInterruptReload and ClientInterruptReload. Only the new calls are listed.
    reliable if (Role == ROLE_Authority)
        ClientPlayReloadStart, ClientPlayReloadLoop, ClientReloadEnd;
}

static function PreloadAssets (Inventory Inv, optional bool bSkipRefCount)
{
	super.PreloadAssets(Inv, bSkipRefCount);

	default.ScopeLensTex = Texture(DynamicLoadObject(default.ScopeLensTexRef, class'Texture', true));

	if ( KFWeapon(Inv) != none )
	{
		KFWeapon(Inv).FireModeClass[0] = default.FireModeClass[0];
		KFWeapon(Inv).FireModeClass[1] = default.FireModeClass[1];
	}

	if ( SPX464CF(Inv) != none )
	{
		SPX464CF(Inv).ScopeLensTex = default.ScopeLensTex;
	}
}

static function bool UnloadAssets()
{
	if ( super.UnloadAssets() )
	{
		default.ScopeLensTex = none;
		return true;
	}

	return false;
}

simulated function HideBullet()
{
    if (Level.NetMode == NM_DedicatedServer)
        return;
    SetBoneScale(1, 0.001, 'RW_Bullet1');
}

simulated function ShowBullet()
{
    if (Level.NetMode == NM_DedicatedServer)
        return;
    SetBoneScale(1, 1.0, 'RW_Bullet1');
}

//this does a shell eject triggered by anim notify
simulated function Notify_EjectShell()
{
    if ( KFFire(FireMode[0]).ShellEjectEmitter != None )
    {
        if (!bIsReloading)
        KFFire(FireMode[0]).ShellEjectEmitter.Trigger(Self, Instigator);
    }
}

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
	ScheduleNextFidget();
	super.BringUp(PrevWeapon);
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

// ---------------------------------------------------------------------------
//  Zooming
//  The scope is a 3D "portal" scope like the M99 / Crossbow: the world FOV does NOT change, a
//  second view is rendered onto the lens instead. So we skip KFWeapon.ZoomIn (it would also
//  transition the player's FOV to PlayerIronSightFOV, which is what the texture scope uses).
// ---------------------------------------------------------------------------
simulated function ZoomIn(bool bAnimateTransition)
{
    local name CurAnim;
    local float CurFrame, CurRate;

    // Same guard as KFWeapon.ZoomIn
    if (ClientState == WS_PutDown || ClientState == WS_BringUp)
        return;

    Super(BaseKFWeapon).ZoomIn(bAnimateTransition);

    bAimingRifle = True;

    if (KFHumanPawn(Instigator) != None)
        KFHumanPawn(Instigator).SetAiming(True);

    if (Level.NetMode != NM_DedicatedServer && KFPlayerController(Instigator.Controller) != none)
    {
        if (AimInSound != none)
            PlayOwnedSound(AimInSound, SLOT_Interact,,,,, false);
    }

    // Retail only swaps to the iron idle when the current anim is IdleAnim (OnZoomInFinished), so a
    // fidget that is playing when you aim would keep going. Cut it as soon as we start zooming in.
    if (ClientState == WS_ReadyToFire && !bIsReloading)
    {
        GetAnimParams(0, CurAnim, CurFrame, CurRate);

        if (IsFidgetAnim(CurAnim))
            PlayIdle();     // bAimingRifle is true now, so this loops IdleAimAnim (no new fidget)
    }
}

simulated function ZoomOut(bool bAnimateTransition)
{
    Super.ZoomOut(bAnimateTransition);

    bAimingRifle = False;

    if (KFHumanPawn(Instigator) != None)
        KFHumanPawn(Instigator).SetAiming(False);

    if (Level.NetMode != NM_DedicatedServer && KFPlayerController(Instigator.Controller) != none)
    {
        if (AimOutSound != none)
            PlayOwnedSound(AimOutSound, SLOT_Interact,,,,, false);

        KFPlayerController(Instigator.Controller).TransitionFOV(KFPlayerController(Instigator.Controller).DefaultFOV, 0.0);
    }
}

// ---------------------------------------------------------------------------
//  3D scope
// ---------------------------------------------------------------------------

// The texture scope is not supported on this weapon: anything that isn't a model scope setting
// is treated as the normal (512) model scope. High detail (1024 portal) is still honoured.
simulated function ForceModelScope()
{
    if (KFScopeDetail != KF_ModelScope && KFScopeDetail != KF_ModelScopeHigh)
        KFScopeDetail = KF_ModelScope;
}

simulated function LoadScopeMaterials()
{
    if (ScopeLensTex == none)
        ScopeLensTex = Texture(DynamicLoadObject(ScopeLensTexRef, class'Texture', true));
}

simulated function bool ShouldDrawPortal()
{
    return bAimingRifle;
}

simulated function PostBeginPlay()
{
    Super.PostBeginPlay();

    // Pick up the player's scope detail setting, but never the texture scope
    KFScopeDetail = class'KFMod.KFWeapon'.default.KFScopeDetail;
    ForceModelScope();

    UpdateScopeMode();
}

// Adjust a single FOV based on the current aspect ratio. AdjustFOV is the default
// NON-aspect-ratio-adjusted FOV to adjust.
simulated function float CalcAspectRatioAdjustedFOV(float AdjustFOV)
{
    local KFPlayerController KFPC;
    local float ResX, ResY;
    local float AspectRatio;

    KFPC = KFPlayerController(Level.GetLocalPlayerController());

    if (KFPC == none)
        return AdjustFOV;

    ResX = float(GUIController(KFPC.Player.GUIController).ResX);
    ResY = float(GUIController(KFPC.Player.GUIController).ResY);
    AspectRatio = ResX / ResY;

    if (KFPC.bUseTrueWideScreenFOV && AspectRatio >= 1.60)
        return CalcFOVForAspectRatio(AdjustFOV);

    return AdjustFOV;
}

// Called by KFWeapon.InitFOV and when the player changes the scope setting in the menu
simulated function AdjustIngameScope()
{
    ForceModelScope();

    if (bAimingRifle)
    {
        if (KFScopeDetail == KF_ModelScopeHigh && default.ZoomedDisplayFOVHigh > 0)
            DisplayFOV = CalcAspectRatioAdjustedFOV(default.ZoomedDisplayFOVHigh);
        else
            DisplayFOV = CalcAspectRatioAdjustedFOV(default.ZoomedDisplayFOV);
    }

    UpdateScopeMode();
}

// Builds the scripted texture -> combiner -> shader chain that ends up on Skins[LenseMaterialID]
simulated function UpdateScopeMode()
{
    local int PortalSize;

    if (Level.NetMode == NM_DedicatedServer || Instigator == none
        || !Instigator.IsLocallyControlled() || !Instigator.IsHumanControlled())
        return;

    ForceModelScope();
    LoadScopeMaterials();

    if (KFScopeDetail == KF_ModelScopeHigh)
    {
        scopePortalFOV = scopePortalFOVHigh;
        ZoomedDisplayFOV = CalcAspectRatioAdjustedFOV(default.ZoomedDisplayFOVHigh);
        PortalSize = 1024;
    }
    else
    {
        scopePortalFOV = default.scopePortalFOV;
        ZoomedDisplayFOV = CalcAspectRatioAdjustedFOV(default.ZoomedDisplayFOV);
        PortalSize = 512;
    }

    if (ScopeScriptedTexture == none)
        ScopeScriptedTexture = ScriptedTexture(Level.ObjectPool.AllocateObject(class'ScriptedTexture'));

    ScopeScriptedTexture.FallBackMaterial = ScopeLensTex;
    ScopeScriptedTexture.SetSize(PortalSize, PortalSize);
    ScopeScriptedTexture.Client = Self;

    if (ScriptedScopeCombiner == none)
    {
        // Lens/reticle texture * live view, with the alpha taken from the mask texture
        ScriptedScopeCombiner = Combiner(Level.ObjectPool.AllocateObject(class'Combiner'));
        ScriptedScopeCombiner.Material1 = ScopeLensTex;
        ScriptedScopeCombiner.Material2 = ScopeScriptedTexture;
        ScriptedScopeCombiner.Mask = ScopeLensTex;
        ScriptedScopeCombiner.FallbackMaterial = Shader'ScopeShaders.Zoomblur.LensShader';
        ScriptedScopeCombiner.CombineOperation = CO_Multiply;
        ScriptedScopeCombiner.AlphaOperation = AO_Use_Mask;
    }

    // Glow pass: D2's alpha channel is the glow mask (dot + outline). Adding D2's own colour weighted
    // by that alpha on top of (scene * lens) keeps the reticle bright in dark areas.
    if (ScopeGlowCombiner == none && ScopeLensTex != none)
    {
        ScopeGlowCombiner = Combiner(Level.ObjectPool.AllocateObject(class'Combiner'));
        ScopeGlowCombiner.Material1 = ScriptedScopeCombiner;    // scene * lens
        ScopeGlowCombiner.Material2 = ScopeLensTex;             // glow colour = D2 RGB
        ScopeGlowCombiner.Mask = ScopeLensTex;                  // glow amount = D2 alpha
        ScopeGlowCombiner.CombineOperation = CO_AlphaBlend_With_Mask;
        ScopeGlowCombiner.AlphaOperation = AO_Use_Alpha_From_Material1;
    }

    if (ScopeScriptedShader == none)
    {
        ScopeScriptedShader = Shader(Level.ObjectPool.AllocateObject(class'Shader'));
        ScopeScriptedShader.Diffuse = ScriptedScopeCombiner;
        if (ScopeGlowCombiner != none)
            ScopeScriptedShader.SelfIllumination = ScopeGlowCombiner;
        else
            ScopeScriptedShader.SelfIllumination = ScriptedScopeCombiner;
        ScopeScriptedShader.FallbackMaterial = Shader'ScopeShaders.Zoomblur.LensShader';
    }

    bInitializedScope = true;
}

// Called by the engine whenever the scripted texture needs redrawing
simulated event RenderTexture(ScriptedTexture Tex)
{
    local rotator RollMod;

    RollMod = Instigator.GetViewRotation();

    if (Owner != none && Instigator != none && Tex != none && Tex.Client != none)
        Tex.DrawPortal(0, 0, Tex.USize, Tex.VSize, Owner, (Instigator.Location + Instigator.EyePosition()), RollMod, scopePortalFOV);
}

simulated event RenderOverlays(Canvas Canvas)
{
    local int m;
    local PlayerController PC;

    if (Instigator == None)
        return;

    PC = PlayerController(Instigator.Controller);

    if (PC == None)
        return;

    if (!bInitializedScope)
        UpdateScopeMode();

    // draw muzzleflashes/smoke for all fire modes so idle state won't
    // cause emitters to just disappear
    Canvas.DrawActor(None, false, true); // clear the z-buffer

    for (m = 0; m < NUM_FIRE_MODES; m++)
    {
        if (FireMode[m] != None)
            FireMode[m].DrawMuzzleFlash(Canvas);
    }

    SetLocation(Instigator.Location + Instigator.CalcDrawOffset(self));
    SetRotation(Instigator.GetViewRotation() + ZoomRotInterp);

    PreDrawFPWeapon();

    if (bAimingRifle)
    {
        if (ShouldDrawPortal() && ScopeScriptedTexture != none && ScopeScriptedShader != none)
        {
            Skins[LenseMaterialID] = ScopeScriptedShader;
            ScopeScriptedTexture.Client = Self;     // can get corrupted
            ScopeScriptedTexture.Revision = (ScopeScriptedTexture.Revision + 1);
        }
        else
        {
            Skins[LenseMaterialID] = default.Skins[LenseMaterialID];
        }

        bDrawingFirstPerson = true;
        Canvas.DrawBoundActor(self, false, false, DisplayFOV, PC.Rotation, rot(0,0,0), Instigator.CalcZoomedDrawOffset(self));
        bDrawingFirstPerson = false;
    }
    else
    {
        // Not aiming: back to the normal lens skin, no portal rendering
        Skins[LenseMaterialID] = default.Skins[LenseMaterialID];

        bDrawingFirstPerson = true;
        Canvas.DrawActor(self, false, false, DisplayFOV);
        bDrawingFirstPerson = false;
    }
}

simulated function FreeScopeObjects()
{
    if (ScopeScriptedTexture != None)
    {
        ScopeScriptedTexture.Client = None;
        Level.ObjectPool.FreeObject(ScopeScriptedTexture);
        ScopeScriptedTexture = None;
    }

    if (ScopeGlowCombiner != None)
    {
        ScopeGlowCombiner.Material1 = none;
        ScopeGlowCombiner.Material2 = none;
        ScopeGlowCombiner.Mask = none;
        Level.ObjectPool.FreeObject(ScopeGlowCombiner);
        ScopeGlowCombiner = none;
    }

    if (ScriptedScopeCombiner != None)
    {
        ScriptedScopeCombiner.Material1 = none;
        ScriptedScopeCombiner.Material2 = none;
        ScriptedScopeCombiner.Mask = none;
        Level.ObjectPool.FreeObject(ScriptedScopeCombiner);
        ScriptedScopeCombiner = none;
    }

    if (ScopeScriptedShader != None)
    {
        ScopeScriptedShader.Diffuse = none;
        ScopeScriptedShader.SelfIllumination = none;
        Level.ObjectPool.FreeObject(ScopeScriptedShader);
        ScopeScriptedShader = none;
    }

    bInitializedScope = false;
}

simulated event Destroyed()
{
    FreeScopeObjects();
    Super.Destroyed();
}

simulated function PreTravelCleanUp()
{
    FreeScopeObjects();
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

// Server -> owning client: start one shell-loop anim
simulated function ClientPlayReloadLoop()
{
    // High ping: this can arrive after the reload was already interrupted locally. Playing the
    // loop now would overwrite the End/EndEmpty or fire anim that is already running.
    if (!bIsReloading)
        return;

    PlayAnim(ReloadAnim, ReloadAnimRateMod(ReloadAnimRate), 0.1);
}

// ---------------------------------------------------------------------------
//  Reload start
// ---------------------------------------------------------------------------
exec function ReloadMeNow()
{
    local bool bChamber;

    if (!AllowReload())
        return;

    if (bHasAimingMode && bAimingRifle)
    {
        FireMode[1].bIsFiring = False;

        ZoomOut(false);
        if (Role < ROLE_Authority)
            ServerZoomOut(false);
    }

    // Empty mag -> the start anim also chambers a round
    bChamber = (MagAmmoRemaining == 0);

    bIsReloading = true;
    ReloadTimer = Level.TimeSeconds;
    if (bChamber)
        ReloadRate = NewReloadRate(ReloadStartChamberRate);
    else
        ReloadRate = NewReloadRate(ReloadStartRate);

    bGotoNextShell = true;
    bChamberPending = bChamber;
    bFinishReload = false;
    NumLoadedThisReload = 0;

    ClientPlayReloadStart(bChamber);
    Instigator.SetAnimAction(WeaponReloadAnim);

    if (Level.Game.NumPlayers > 1 && KFGameType(Level.Game).bWaveInProgress && KFPlayerController(Instigator.Controller) != none &&
        Level.TimeSeconds - KFPlayerController(Instigator.Controller).LastReloadMessageTime > KFPlayerController(Instigator.Controller).ReloadMessageDelay)
    {
        KFPlayerController(Instigator.Controller).Speech('AUTO', 2, "");
        KFPlayerController(Instigator.Controller).LastReloadMessageTime = Level.TimeSeconds;
    }
}

// Server -> owning client (runs locally on listen/standalone). bChamber is sent explicitly so
// the client doesn't depend on MagAmmoRemaining having replicated. Replaces the base ClientReload.
simulated function ClientPlayReloadStart(bool bChamber)
{
    if (bHasAimingMode && bAimingRifle)
    {
        FireMode[1].bIsFiring = False;

        ZoomOut(false);
        if (Role < ROLE_Authority)
            ServerZoomOut(false);
    }

    bIsReloading = true;
    bFinishReload = false;
    ShowBullet();

    if (bChamber)
        PlayAnim(ReloadStartChamberAnim, ReloadAnimRateMod(ReloadAnimRate), 0.1);
    else
        PlayAnim(ReloadStartAnim, ReloadAnimRateMod(ReloadAnimRate), 0.1);
}

// ---------------------------------------------------------------------------
//  Reload end
// ---------------------------------------------------------------------------

// Play the End anim and block firing until it's done. Safe to call on any machine.
simulated function PlayReloadEnd()
{
    if (Level.NetMode != NM_DedicatedServer)
        PlayAnim(ReloadEndAnim, ReloadAnimRateMod(ReloadAnimRate), 0.15);

    //FireMode[0].NextFireTime = Level.TimeSeconds + NewReloadRate(ReloadEndRate);
}

// Server only: magazine is full / out of ammo, wind the reload down
function BeginReloadEnd()
{
    ReloadTimer = Level.TimeSeconds;
    ReloadRate = NewReloadRate(ReloadEndRate);

    bGotoNextShell = false;
    bFinishReload = true;

    ClientReloadEnd();
}

simulated function ClientReloadEnd()
{
    // Same race: a late End RPC must not restart or replace an interrupt that was handled locally
    if (!bIsReloading)
        return;

    bFinishReload = true;
    PlayReloadEnd();
}


simulated function ClientFinishReloading()
{
    local bool bEndedLocally;

    // bIsReloading is already false if we ended the reload on this client ourselves (fired through
    // the End anim). The server can finish the same reload on its own tick just before it sees our
    // interrupt, and this RPC then lands ~ping later, on top of the fire anim.
    bEndedLocally = !bIsReloading;

    bFinishReload = false;

    if (bEndedLocally)
    {
        // Skip PlayIdle (it would cut the fire anim) but keep the pending-switch part of the retail version
        if (Instigator != none && Instigator.Controller != none && Instigator.PendingWeapon != none && Instigator.PendingWeapon != self)
            Instigator.Controller.ClientSwitchToBestWeapon();
        return;
    }
    ScheduleNextFidget();
    Super.ClientFinishReloading();
}

// ---------------------------------------------------------------------------
//  Interrupting (firing / weapon switch). Retail calls these from KFWeapon.InterruptReload.
//  We don't call Super: the base versions PlayIdle() which would cut off our End anim.
// ---------------------------------------------------------------------------
//simulated function bool InterruptReload()
//{
//    // End anim is already running, let it finish
//    if (bIsReloading && bFinishReload)
//        return false;
//
//    return Super.InterruptReload();
//}

simulated function ServerInterruptReload()
{
    if (!bIsReloading /*|| bFinishReload*/)
        return;

    bDoSingleReload = false;
    bIsReloading = false;
    bReloadEffectDone = false;
    bGotoNextShell = false;
    bChamberPending = false;
    bFinishReload = false;

    //PlayReloadEnd();
}

simulated function ClientInterruptReload()
{
    if (!bIsReloading)
        return;

    bIsReloading = false;
    bFinishReload = false;

    //PlayReloadEnd();
}

// ---------------------------------------------------------------------------
//  The reload state machine (server side)
//
//    Start / StartChamber --> [bGotoNextShell] --> Loop anim --> insert shell --> wait NextShellRate
//                                  ^                                                      |
//                                  +------------------------------------------------------+
//    when full / out of ammo: End anim --> [bFinishReload] --> ActuallyFinishReloading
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
    else
    {
        if ((Level.TimeSeconds - ReloadTimer) >= ReloadRate)
        {
            if (bFinishReload)
            {
                // End anim is done
                bFinishReload = false;
                bGotoNextShell = false;
                ActuallyFinishReloading();
                return;
            }

            if (bGotoNextShell)
            {
                // The chamber-start anim just finished: it puts one shell in the mag
                if (bChamberPending)
                {
                    bChamberPending = false;
                    AddReloadedAmmo();
                    NumLoadedThisReload++;
                }

                // Full, or nothing left in reserve -> wrap up
                if (MagAmmoRemaining >= MagCapacity || MagAmmoRemaining >= AmmoAmount(0))
                {
                    BeginReloadEnd();
                    return;
                }

                // Start the next shell loop anim. The shell itself is inserted when it finishes.
                ReloadTimer = Level.TimeSeconds;
                ReloadRate = NewReloadRate(default.ReloadRate);
                bGotoNextShell = false;
                ClientPlayReloadLoop();
                return;
            }

            // Loop anim reached the insertion point
            AddReloadedAmmo();
            NumLoadedThisReload++;

            Instigator.SetAnimAction(WeaponReloadAnim);

            // Don't finish here, the next tick decides whether to loop again or play End. That way the
            // weapon doesn't snap to idle the instant the last shell goes in.
            ReloadTimer = Level.TimeSeconds;
            ReloadRate = NewReloadRate(NextShellRate);
            bGotoNextShell = true;
        }
        else if (!bReloadEffectDone && Level.TimeSeconds - ReloadTimer >= ReloadRate / 2)
        {
            bReloadEffectDone = true;
            ClientReloadEffects();
        }
    }
}

defaultproperties
{
     // --- Reload ------------------------------------------------------------
     MagCapacity=8
     ReloadStartRate=0.36
     ReloadStartChamberRate=2.1             // tune to Reload_Start_Chamber length
     ReloadEndRate=1.0
     ReloadStartAnim="Reload_Open"
     ReloadStartChamberAnim="Reload_Open_Shell"
     ReloadEndAnim="Reload_Close"
     ReloadAnimRate=1.0
     bHoldToReload=True
     WeaponReloadAnim=Reload_Winchester
     // Loop anim
     ReloadAnim="Reload_Insert"
     ReloadRate=0.5              // Time until the shell is inserted
     NextShellRate=0.25

     // --- Idle fidgets ------------------------------------------------------
     IdleFidgetAnims(0)="Guncheck_v1"
     IdleFidgetAnims(1)="Guncheck_v2"
     IdleFidgetAnims(2)="Guncheck_v3"
     FidgetAnimRate=1.0
     FidgetTweenTime=0.15
     FidgetMinDelay=30.0
     FidgetRandDelay=30.0
     LastFidgetIndex=-1

     // --- 3D scope -----------------------------------------------------
     bHasScope=True
     KFScopeDetail=KF_ModelScope
     LenseMaterialID=2
     scopePortalFOV=9.0                    // (M99: 13.33 = 3x, Crossbow: 12 = 2.5x) Setting it to 20 didn't have any zoom
     scopePortalFOVHigh=9.0
     ZoomedDisplayFOVHigh=25
     ScopeLensTexRef="KF2_Weapons.SPX.Wep_1stP_Kobra_Lens_D"   //(RGB lens + alpha glow mask)

     // --- Weapon ------------------------------------------------------------
     IdleAimAnim=Idle_Iron
     PlayerViewOffset=(X=30.0,Y=15,Z=-5.0)
     DisplayFOV=60.000000
     StandardDisplayFOV=60.000000
     PlayerIronSightFOV=45 // NOT used by the 3D scope (world FOV doesn't change); only kept because KFWeapon.InitFOV reads it
     ZoomedDisplayFOV=25 // Fov of the GUN in ADS
     ZoomInRotation=(Pitch=-910,Yaw=0,Roll=2910)
     BringUpTime=0.4
     PutDownTime=0.4
     PutDownAnimRate=1.0
     AttachmentClass=Class'SPX464Attachment'
     MeshRef="KF2_Weapons.SPX464_1st"
     Mesh=SkeletalMesh'KF2_Weapons.SPX464_1st'
     SleeveNum=0
     SkinRefs(1)="KF2_Weapons.SPX.SPX_cmb"
     SkinRefs(2)="KF_Weapons_Trip_T.Rifles.CBLens_cmb"
     Skins(1)=Combiner'KF2_Weapons.SPX.SPX_cmb'
     Skins(2)=Combiner'KF_Weapons_Trip_T.Rifles.CBLens_cmb'
     SelectSoundRef="KF_RifleSnd.Rifle_Select"
     FireModeClass(0)=class'SPX464Fire'
     SelectAnim="Select"
     SelectAnimRate=1.0
     PickupClass=class'SPX464Pickup'
     ItemName="SPX 464 Centerfire"
     Weight=6
     Priority=140

     // --- Icons ---
     TraderInfoTexture=texture'KF2_Weapons.SPX.SPX_Trader'
     HudImage=texture'KF2_Weapons.SPX.SPX_Unselect'
     SelectedHudImage=texture'KF2_Weapons.SPX.SPX_Select'
     HudImageRef="KF2_Weapons.SPX.SPX_Unselect"
     SelectedHudImageRef="KF2_Weapons.SPX.SPX_Select"
}
