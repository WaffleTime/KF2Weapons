class MosinNagantAttachment extends KFWeaponAttachment;

// Stops flashes from alt fire
simulated event ThirdPersonEffects()
{
	local PlayerController PC;

	if ( (Level.NetMode == NM_DedicatedServer) || (Instigator == None) )
		return;

	// new Trace FX - Ramm
	if (FiringMode == 0)
	{
		if ( OldSpawnHitCount != SpawnHitCount )
		{
			OldSpawnHitCount = SpawnHitCount;
			GetHitInfo();
			PC = Level.GetLocalPlayerController();
			if ( ((Instigator != None) && (Instigator.Controller == PC)) || (VSize(PC.ViewTarget.Location - mHitLocation) < 4000) )
			{
				if( mHitActor!=None )
					Spawn(class'ROBulletHitEffect',,, mHitLocation, Rotator(-mHitNormal));
				CheckForSplash();
				SpawnTracer();
			}
		}
	}

  	if ( FlashCount>0 )
	{
		if( KFPawn(Instigator)!=None )
		{
			if (FiringMode == 0)
			{
				KFPawn(Instigator).StartFiringX(false,bRapidFire);
			}
			else
            {
                KFPawn(Instigator).StartFiringX(true,bRapidFire);
            }
		}

		if(FiringMode == 0 && bDoFiringEffects )
		{
    		PC = Level.GetLocalPlayerController();

    		if ( (Level.TimeSeconds - LastRenderTime > 0.2) && (Instigator.Controller != PC) )
    			return;

    		WeaponLight();

    		DoFlashEmitter();

    		if ( (mShellCaseEmitter == None) && (Level.DetailMode != DM_Low) && !Level.bDropDetail )
    		{
    			mShellCaseEmitter = Spawn(mShellCaseEmitterClass);
    			if ( mShellCaseEmitter != None )
    			    AttachToBone(mShellCaseEmitter, ShellEjectBoneName);
    		}
    		if (mShellCaseEmitter != None)
    			mShellCaseEmitter.mStartParticles++;
		}
	}
	else
	{
		GotoState('');
		if( KFPawn(Instigator)!=None )
			KFPawn(Instigator).StopFiring();
	}
}

defaultproperties
{
    mMuzFlashClass=Class'ROEffects.MuzzleFlash3rdSTG'
    mTracerClass=Class'KFMod.KFLargeTracer'
    bHeavy=True
    SplashEffect=Class'BulletSplashEmitter'
    CullDistance=5000.000000
    Mesh=SkeletalMesh'KF2_Weapons.Mosin_3rd'

    MovementAnims(0)=JogF_M14
    MovementAnims(1)=JogB_M14
    MovementAnims(2)=JogL_M14
    MovementAnims(3)=JogR_M14
    CrouchAnims(0)=CHwalkF_M14
    CrouchAnims(1)=CHwalkB_M14
    CrouchAnims(2)=CHwalkL_M14
    CrouchAnims(3)=CHwalkR_M14
    WalkAnims(0)=WalkF_M14
    WalkAnims(1)=WalkB_M14
    WalkAnims(2)=WalkL_M14
    WalkAnims(3)=WalkR_M14
    AirStillAnim=JumpF_Mid
    AirAnims(0)=JumpF_Mid
    AirAnims(1)=JumpF_Mid
    AirAnims(2)=JumpL_Mid
    AirAnims(3)=JumpR_Mid
    TakeoffStillAnim=JumpF_Takeoff
    TakeoffAnims(0)=JumpF_Takeoff
    TakeoffAnims(1)=JumpF_Takeoff
    TakeoffAnims(2)=JumpL_Takeoff
    TakeoffAnims(3)=JumpR_Takeoff
    LandAnims(0)=JumpF_Land
    LandAnims(1)=JumpF_Land
    LandAnims(2)=JumpL_Land
    LandAnims(3)=JumpR_Land

    TurnRightAnim=TurnR_M14
    TurnLeftAnim=TurnL_M14
    CrouchTurnRightAnim=CH_TurnR_M14
    CrouchTurnLeftAnim=CH_TurnL_M14
    IdleRestAnim=Idle_M14//Idle_Rest
    IdleCrouchAnim=CHIdle_M14
    IdleSwimAnim=Swim_Tread
    IdleWeaponAnim=Idle_M14//Idle_Rifle
    IdleHeavyAnim=Idle_M14//Idle_Biggun
    IdleRifleAnim=Idle_M14//Idle_Rifle
    IdleChatAnim=Fire_spSinper
    FireAnims(0)=Fire_spSinper
    FireAnims(1)=Fire_spSinper
    FireAnims(2)=Fire_spSinper
    FireAnims(3)=Fire_spSinper
    FireAltAnims(0)=Attack1_Knife
    FireAltAnims(1)=Attack1_Knife
    FireAltAnims(2)=Attack1_Knife
    FireAltAnims(3)=Attack1_Knife
    FireCrouchAnims(0)=CHFire_spSinper
    FireCrouchAnims(1)=CHFire_spSinper
    FireCrouchAnims(2)=CHFire_spSinper
    FireCrouchAnims(3)=CHFire_spSinper
    FireCrouchAltAnims(0)=CHAttack1_Knife
    FireCrouchAltAnims(1)=CHAttack1_Knife
    FireCrouchAltAnims(2)=CHAttack1_Knife
    FireCrouchAltAnims(3)=CHAttack1_Knife
    HitAnims(0)=HitF_M14
    HitAnims(1)=HitB_M14
    HitAnims(2)=HitL_M14
    HitAnims(3)=HitR_M14
    PostFireBlendStandAnim=Blend_M14
    PostFireBlendCrouchAnim=CHBlend_M14
}
