class KRISS extends KFWeap_Base;

// Alt fire switches between full and semi auto
simulated function AltFire(float F)
{
    if ( ReadyToFire(0) )
        DoToggle();
}

// Puts the client into the FireLoop state, as ScrN's rifles do
simulated function bool StartFire(int Mode)
{
    if ( !super.StartFire(Mode) )
        return false;

    if ( Mode != 0 || FireMode[Mode].bWaitForRelease )
        return true;

    if ( FireMode[Mode].IsInState('FireLoop') )
        return false;

    AnimStopLooping();
    FireMode[Mode].GotoState('FireLoop');
    return FireMode[Mode].IsInState('FireLoop');
}

// FireAnim is only used for single shots, so never follow it with the loop end anim.
// (No fire mode check: you can switch to full auto while the shot is still playing.)
simulated function AnimEnd(int Channel)
{
    local name Seq;
    local float Frame, Rate;

    if ( Channel == 0 && ClientState == WS_ReadyToFire )
    {
        GetAnimParams(0, Seq, Frame, Rate);

        if ( Seq == FireMode[0].FireAnim )
        {
            PlayIdle();
            return;
        }
    }

    super.AnimEnd(Channel);
}

defaultproperties
{
     ItemName="Kriss"
     Description="The latest in compact bullet redistribution, it is a fire hose of destruction."

     IdleFidgetAnims(0)="Guncheck_v1"
     IdleFidgetAnims(1)="Guncheck_v2"
     IdleFidgetAnims(2)="Guncheck_v3"

     FireModeClass(0)=class'KRISSFire'
     FireModeClass(1)=class'KFMod.NoFire'
     AttachmentClass=class'KRISSAttachment'    // placeholder
     PickupClass=class'KRISSPickup'

     MagCapacity=33
     ReloadRate=2.07
     ReloadAnim="Reload_Empty_Elite"
     ReloadShortRate=1.95
     ReloadShortAnim="Reload_Half_Elite"
     ReloadAnimRate=1.0
     WeaponReloadAnim="Reload_Kriss"
     SelectAnim="Equip"
     PutDownAnim="Putaway"
     IdleAnim="Idle"
     IdleAimAnim="Idle_Iron"

     MeshRef="KF2_Weapons.KRISS_1st"
     SleeveNum=0
     SkinRefs(1)="KF2_Weapons.KRISS.KRISS_cmb"
     Skins(1)=Combiner'KF2_Weapons.KRISS.KRISS_cmb'
     SkinRefs(2)="KF2_Weapons.KRISS.KRISSDot_cmb"
     Skins(2)=Combiner'KF2_Weapons.KRISS.KRISSDot_cmb'
     SkinRefs(3)="KF_Weapons2_Trip_T.Special.Aimpoint_sight_shdr"
     Skins(3)=Shader'KF_Weapons2_Trip_T.Special.Aimpoint_sight_shdr'

     PlayerViewOffset=(X=40.0,Y=26.0,Z=-6)
     DisplayFOV=75.0
     StandardDisplayFOV=75.0
     PlayerIronSightFOV=75.0
     ZoomedDisplayFOV=70.0
     bHasAimingMode=true

     HudImageRef="KF2_Weapons.KRISS.KRISS_Unselect"
     SelectedHudImageRef="KF2_Weapons.KRISS.KRISS_Select"
     TraderInfoTexture=Texture'KF2_Weapons.KRISS.KRISS_Trader'
     SelectSoundRef="KF2_Weapons.KRISS.KRISS_Select"

     Weight=6.000000
     Priority=120
     InventoryGroup=3
     GroupOffset=17
     AIRating=0.55
     CurrentRating=0.55
}
