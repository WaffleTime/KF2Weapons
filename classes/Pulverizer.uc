// KF2 Pulverizer for KF1. Visuals are borrowed from the Axe until real assets are imported.
class Pulverizer extends KFMeleeGun;

// Directions: 0 F, 1 FL, 2 FR, 3 B, 4 BL, 5 BR, 6 L, 7 R
var name LightAnims[8];
var name HeavyAnims[8];
var name ComboAnims[8];
var name BlastAnims[8];
var name SettleAnim;

var name ShellBone;
var float ShellShowFrame;       // reload frame on which the new shell appears
var float ReloadFrameRate;      // frames per second of Reload_Half at rate 1.0
var transient float ShellShowTime, ShellGraceTime;

var array<byte> Chain_F, Chain_B, Chain_L, Chain_R;
var int MaxChain;

var byte AttackDir;     // direction of the current swing, used by client and server
var byte ChainStart;

var bool bUseAnimNotifies;      // set true once the sequences have NotifyDamage
var byte SwingMode;             // fire mode of the latest swing
var float LastSwingTime, LastHitTime;
var float HitCredit;            // server: notify hits it will currently accept
var int ChainCount, SideCount;
var float ComboDeadline;
var byte GraceMode;             // fire mode of the notify hit still waiting for contact
var float GraceEnd;             // 0 when nothing is waiting

replication
{
    reliable if ( Role < ROLE_Authority )
        ServerSetAttackDir, ServerNotifyDamage;
    reliable if ( Role == ROLE_Authority )
        ClientPlayBlast;
}

// Swing against your movement, alternating left and right when standing still
simulated function byte ChooseDir()
{
    local vector Move, X, Y, Z;
    local rotator R;
    local float Fwd, Side;

    Move = Instigator.Acceleration;
    if ( VSize(Move) < 1 )
        Move = Instigator.Velocity;
    Move.Z = 0;

    if ( VSize(Move) < 1 )
    {
        SideCount++;
        if ( (SideCount & 1) > 0 )
            return 6;
        return 7;
    }

    R = Instigator.GetViewRotation();
    R.Pitch = 0;
    R.Roll = 0;
    GetAxes(R, X, Y, Z);
    Fwd = Normal(Move) dot X;
    Side = Normal(Move) dot Y;

    // Mostly sideways: moving right swings "left" and vice versa, as in KF2
    if ( Abs(Fwd) < Abs(Side) * 0.414 )
    {
        if ( Side > 0 )
            return 6;
        return 7;
    }

    if ( Abs(Side) < Abs(Fwd) * 0.414 )
    {
        if ( Fwd > 0 )
            return 0;
        return 3;
    }

    if ( Fwd > 0 )
    {
        if ( Side < 0 )
            return 1;
        return 2;
    }

    if ( Side < 0 )
        return 4;
    return 5;
}

simulated function byte ChainDir(int Index)
{
    switch ( ChainStart )
    {
        case 6:  return Chain_L[Index];
        case 7:  return Chain_R[Index];
        case 3:
        case 4:
        case 5:  return Chain_B[Index];
        default: return Chain_F[Index];
    }
}

// Runs on client and server, so both agree on whether this swing continues the combo
simulated function bool AdvanceChain(bool bHeavy)
{
    if ( !bHeavy && ChainCount < MaxChain && Level.TimeSeconds < ComboDeadline )
    {
        ChainCount++;
        return true;
    }

    ChainCount = 0;
    return false;
}

// Picks the animation for a new swing
simulated function name BeginAttack(bool bHeavy, bool bCombo, out float Tween)
{
    local byte Dir;
    local name Anim;

    if ( bCombo )
    {
        Dir = ChainDir(ChainCount - 1);
        Anim = ComboAnims[Dir];
        Tween = 0.0;
    }
    else
    {
        Dir = ChooseDir();
        ChainStart = Dir;
        Tween = 0.1;
        if ( bHeavy )
            Anim = HeavyAnims[Dir];
        else
            Anim = LightAnims[Dir];
    }

    AttackDir = Dir;
    if ( Role < ROLE_Authority )
        ServerSetAttackDir(Dir);

    return SafeAnim(Anim, LightAnims[0]);
}

// Called by AnimNotify_Script (NotifyName=NotifyDamage) on the owning player
simulated function NotifyDamage()
{
    if ( !bUseAnimNotifies || Instigator == none || !Instigator.IsLocallyControlled() || !Instigator.IsHumanControlled() )
        return;

    StartNotifyHit(SwingMode);

    if ( Role < ROLE_Authority )
        ServerNotifyDamage(SwingMode);
}

// Hits at once if something is there, otherwise waits out the grace period
simulated function StartNotifyHit(byte Mode)
{
    local PulverizerMeleeFire Swing;

    Swing = PulverizerMeleeFire(FireMode[Mode]);
    GraceMode = Mode;
    GraceEnd = Level.TimeSeconds + Swing.HitGrace / Swing.GetFireSpeed();
    CheckNotifyHit();
}

simulated function CheckNotifyHit()
{
    local PulverizerMeleeFire Swing;

    if ( GraceEnd == 0 )
        return;

    if ( bIsReloading || Instigator == none || Instigator.Health <= 0 )
    {
        GraceEnd = 0;
        return;
    }

    Swing = PulverizerMeleeFire(FireMode[GraceMode]);

    if ( Level.TimeSeconds < GraceEnd && !Swing.HasContact() )
        return;

    // Contact, or time is up (a final swing so that walls still get their impact)
    GraceEnd = 0;
    Swing.SwingHit();
}

// A dedicated server never plays the 1st person animation, so the client tells it when to hit
function ServerNotifyDamage(byte Mode)
{
    local PulverizerMeleeFire Swing;
    local float Interval;

    if ( !bUseAnimNotifies || Mode > 1 || Instigator == none || Instigator.Weapon != self )
        return;

    // Needs a recent swing
    if ( Level.TimeSeconds - LastSwingTime > 2.0 )
        return;

    // Anti-spam that follows attack speed. One credit comes back per 80% of a swing,
    // and two can be saved up, so hits that arrive bunched together still count.
    Swing = PulverizerMeleeFire(FireMode[Mode]);
    Interval = Swing.default.FireRate / Swing.GetFireSpeed();
    HitCredit = FMin(HitCredit + (Level.TimeSeconds - LastHitTime) / (Interval * 0.8), 2.0);
    LastHitTime = Level.TimeSeconds;

    if ( HitCredit < 1.0 )
        return;

    HitCredit -= 1.0;
    StartNotifyHit(Mode);
}

function ServerSetAttackDir(byte Dir)
{
    AttackDir = Min(Dir, 7);
}

// Logs any sequence name that didn't survive the import
simulated function name SafeAnim(name Wanted, name Fallback)
{
    if ( HasAnim(Wanted) )
        return Wanted;

    log("Pulverizer: mesh has no animation" @ Wanted);
    return Fallback;
}

// Stops both fire modes until the blast animation has had time to play
simulated function HoldFire(float Delay)
{
    local int i;

    for ( i = 0; i < 2; i++ )
    {
        if ( FireMode[i] != none )
            FireMode[i].NextFireTime = FMax(FireMode[i].NextFireTime, Level.TimeSeconds + Delay);
    }
}

// Hides the shell when the magazine is empty. During a reload it returns on ShellShowFrame.
simulated function UpdateShell()
{
    if ( Level.NetMode == NM_DedicatedServer )
        return;

    if ( MagAmmoRemaining > 0 || Level.TimeSeconds < ShellGraceTime
        || (bIsReloading && Level.TimeSeconds >= ShellShowTime) )
        SetBoneScale(0, 1.0, ShellBone);
    else
        SetBoneScale(0, 0.0, ShellBone);
}

simulated function BringUp(optional Weapon PrevWeapon)
{
    Super.BringUp(PrevWeapon);
    GraceEnd = 0;
    ShellGraceTime = 0;
    UpdateShell();
}

simulated function ClientReload()
{
    local KFPlayerReplicationInfo KFPRI;
    local float ReloadMulti;

    Super.ClientReload();

    // Perks speed up the animation, so the shell has to appear sooner too
    ReloadMulti = 1.0;
    KFPRI = KFPlayerReplicationInfo(Instigator.PlayerReplicationInfo);
    if ( KFPRI != none && KFPRI.ClientVeteranSkill != none )
        ReloadMulti = KFPRI.ClientVeteranSkill.Static.GetReloadSpeedModifier(KFPRI, self);

    // 0.1 is the tween into the animation
    ShellShowTime = Level.TimeSeconds + 0.1 + ShellShowFrame / (ReloadFrameRate * ReloadAnimRate * ReloadMulti);
}

simulated function ClientPlayBlast(byte Dir, float Recovery)
{
    ShellGraceTime = 0;
    PlayAnim(SafeAnim(BlastAnims[Dir], HeavyAnims[0]), 1.0, 0.1);
    HoldFire(Recovery);
}

// Shells are ready after ReloadRate, but the animation is left to play out.
// (The stock version calls PlayIdle here, which cuts it off.)
simulated function ClientFinishReloading()
{
    bIsReloading = false;

    // The new magazine count can arrive just after this on a high ping
    ShellGraceTime = Level.TimeSeconds + 1.0;

    if ( Instigator.PendingWeapon != none && Instigator.PendingWeapon != self )
        Instigator.Controller.ClientSwitchToBestWeapon();
}

// Play the settle once a swing finishes and no attack button is held
simulated function AnimEnd(int Channel)
{
    local name Seq;
    local float Frame, Rate;

    if ( Channel == 0 && ClientState == WS_ReadyToFire && !FireMode[0].bIsFiring && !FireMode[1].bIsFiring )
    {
        GetAnimParams(0, Seq, Frame, Rate);

        if ( IsSwingAnim(Seq) && HasAnim(SettleAnim) )
        {
            PlayAnim(SettleAnim, 1.0, 0.1);
            return;
        }
    }

    Super.AnimEnd(Channel);
}

simulated function bool IsSwingAnim(name Seq)
{
    local int i;

    for ( i = 0; i < 8; i++ )
    {
        if ( Seq == LightAnims[i] || Seq == HeavyAnims[i] || Seq == ComboAnims[i] )
            return true;
    }

    return false;
}

// Don't let a late server message replace a swing animation with idle
simulated function ClientInterruptReload()
{
    if ( !bIsReloading )
        return;

    bIsReloading = false;
    PlayIdle();
}

// Let any swing cancel a reload, as in KF2
simulated function bool InterruptReload()
{
    if ( !bIsReloading )
        return false;

    ServerInterruptReload();

    if ( Level.NetMode != NM_StandAlone && (Level.NetMode != NM_ListenServer || !Instigator.IsLocallyControlled()) )
        ClientInterruptReload();

    return true;
}

// Own shell counter, in case the HUD hides ammo for melee weapons
//simulated event RenderOverlays(Canvas Canvas)
//{
//    Super.RenderOverlays(Canvas);
//
//    Canvas.Font = Canvas.SmallFont;
//    Canvas.SetDrawColor(255,255,255,255);
//    Canvas.SetPos(Canvas.ClipX * 0.80, Canvas.ClipY * 0.85);
//    Canvas.DrawText("SHELLS " $ MagAmmoRemaining $ " / " $ Max(AmmoAmount(0) - MagAmmoRemaining, 0));
//}

// The magazine must never hold more than the total ammo. If it does, ConsumeAmmo
// fails without counting the magazine down, and the blast never runs out.
function SyncMag()
{
    if ( MagAmmoRemaining > AmmoAmount(0) )
        MagAmmoRemaining = AmmoAmount(0);
}

function GiveTo(Pawn Other, optional Pickup Pickup)
{
    Super.GiveTo(Other, Pickup);
    SyncMag();
}

simulated function WeaponTick(float dt)
{
    Super.WeaponTick(dt);

    CheckNotifyHit();

    if ( Role == ROLE_Authority )
        SyncMag();

    if ( Instigator != none && Instigator.IsLocallyControlled() )
    {
        CheckFinishedAnim();
        UpdateShell();
    }
}

// Backup for AnimEnd: it can go by while an attack button still counts as held,
// which leaves the hammer frozen on the last frame of a swing
simulated function CheckFinishedAnim()
{
    local name Seq;
    local float Frame, Rate;

    if ( ClientState != WS_ReadyToFire || bIsReloading || IsAnimating(0) )
        return;

    // Another swing is still due
    if ( Level.TimeSeconds < FireMode[0].NextFireTime + 0.1 || Level.TimeSeconds < FireMode[1].NextFireTime + 0.1 )
        return;

    GetAnimParams(0, Seq, Frame, Rate);

    if ( Seq == IdleAnim )
        return;

    if ( IsSwingAnim(Seq) && HasAnim(SettleAnim) )
        PlayAnim(SettleAnim, 1.0, 0.1);
    else
        PlayIdle();
}

simulated function bool HasAmmo()
{
	return super(KFWeapon).HasAmmo();
}

//this does a shell eject triggered by anim notify
simulated function Notify_EjectShell()
{
    if ( PulverizerFireB(FireMode[1]).ShellEjectEmitter != None )
    {
        if (!bIsReloading)
        PulverizerFireB(FireMode[1]).ShellEjectEmitter.Trigger(Self, Instigator);
    }
}

defaultproperties
{
    ItemName="Pulverizer"
    Description="A sledgehammer combined with a makeshift shotgun."

    MagCapacity=5
    ReloadRate=2.8
    ReloadAnim="Reload_Half"
    ReloadAnimRate=1.000000
    bConsumesPhysicalAmmo=true
    WeaponReloadAnim=Reload_Shotgun

    FireModeClass(0)=class'PulverizerFire'
    FireModeClass(1)=class'PulverizerFireB'
    PickupClass=class'PulverizerPickup'
    AttachmentClass=class'PulverizerAttachment'

    Weight=6.000000
    weaponRange=90.000000
    ChopSlowRate=1.0
    bSpeedMeUp=true
    bIsTier3Weapon=true
    bMeleeWeapon=False
    bShowChargingBar=True
    Priority=100
    GroupOffset=6

    BloodyMaterialRef="KF2_Weapons.Pulverizer.PulverizerBlood_cmb"
    BloodyMaterial=Combiner'KF2_Weapons.Pulverizer.PulverizerBlood_cmb'
    BloodSkinSwitchArray=1
    MeshRef="KF2_Weapons.Pulverizer_1st"
    SkinRefs(1)="KF2_Weapons.Pulverizer.Pulverizer_cmb"
    Skins(1)=Combiner'KF2_Weapons.Pulverizer.Pulverizer_cmb'
    SleeveNum=0
    PlayerViewOffset=(X=15.0,Y=27,Z=-15.0)
    bUseAnimNotifies=True
    DisplayFOV=75.000000
    StandardDisplayFOV=75.0
    BobDamping=8.000000
    IconCoords=(X1=169,Y1=39,X2=241,Y2=77)
    HudImageRef="KF2_Weapons.Pulverizer.Pulverizer_Unselect"
    SelectedHudImageRef="KF2_Weapons.Pulverizer.Pulverizer_Select"
    TraderInfoTexture=Texture'KF2_Weapons.Pulverizer.Pulverizer_Trader'
    SelectSoundRef="KF2_Weapons.Pulverizer.Pulverizer_Select"
    AIRating=0.4
    CurrentRating=0.5

    SelectAnim="Equip"
    PutDownAnim="PutAway"
    IdleAnim="Idle"
    BringUpTime=0.46
    PutDownTime=0.55
    SettleAnim="Settle_V1"
    ShellBone="RW_Shell1"
    ShellShowFrame=90
    ReloadFrameRate=66.23
    MaxChain=3

    LightAnims(0)="Atk_F"
    HeavyAnims(0)="Atk_H_F"
    ComboAnims(0)="Combo_F"
    BlastAnims(0)="HardFire_F"
    LightAnims(1)="Atk_F"
    HeavyAnims(1)="Atk_H_F"
    ComboAnims(1)="Combo_FL"
    BlastAnims(1)="HardFire_F"
    LightAnims(2)="Atk_F"
    HeavyAnims(2)="Atk_H_F"
    ComboAnims(2)="Combo_FR"
    BlastAnims(2)="HardFire_F"
    LightAnims(3)="Atk_B"
    HeavyAnims(3)="Atk_H_B"
    ComboAnims(3)="Combo_BL"
    BlastAnims(3)="HardFire_B"
    LightAnims(4)="Atk_B"
    HeavyAnims(4)="Atk_H_B"
    ComboAnims(4)="Combo_BL"
    BlastAnims(4)="HardFire_B"
    LightAnims(5)="Atk_B"
    HeavyAnims(5)="Atk_H_B"
    ComboAnims(5)="Combo_BR"
    BlastAnims(5)="HardFire_B"
    LightAnims(6)="Atk_L"
    HeavyAnims(6)="Atk_H_L"
    ComboAnims(6)="Combo_L"
    BlastAnims(6)="HardFire_L"
    LightAnims(7)="Atk_R"
    HeavyAnims(7)="Atk_H_R"
    ComboAnims(7)="Combo_R"
    BlastAnims(7)="HardFire_R"

    Chain_F(0)=2
    Chain_F(1)=1
    Chain_F(2)=2
    Chain_F(3)=1
    Chain_B(0)=5
    Chain_B(1)=1
    Chain_B(2)=4
    Chain_B(3)=2
    Chain_L(0)=7
    Chain_L(1)=1
    Chain_L(2)=2
    Chain_L(3)=6
    Chain_L(4)=7
    Chain_R(0)=6
    Chain_R(1)=2
    Chain_R(2)=1
    Chain_R(3)=7
    Chain_R(4)=6
}
