class MosinNagantFireB extends ScrnMeleeFire;

//Added from KFShotgunFire
//We want the player to lunge when using this
var() vector KickMomentum;
var() vector NewMomentum; // For checking the momentum after calculating player's viewrotation

simulated event ModeDoFire() // Removed ChopSlowRate
{
	local float Rec;

	if (!AllowFire())
		return;

	Rec = GetFireSpeed();
	SetTimer(DamagedelayMin/Rec, False);
	FireRate = default.FireRate/Rec;
	FireAnimRate = default.FireAnimRate*Rec;
	ReloadAnimRate = default.ReloadAnimRate*Rec;

	if (MaxHoldTime > 0.0)
		HoldTime = FMin(HoldTime, MaxHoldTime);

	// server
	if (Weapon.Role == ROLE_Authority)
	{
		Weapon.ConsumeAmmo(ThisModeNum, Load);
		DoFireEffect();

		HoldTime = 0;   // if bot decides to stop firing, HoldTime must be reset first
		if ( (Instigator == None) || (Instigator.Controller == None) )
			return;

		if ( AIController(Instigator.Controller) != None )
			AIController(Instigator.Controller).WeaponFireAgain(BotRefireRate, true);

		Instigator.DeactivateSpawnProtection();
	}
	
    //Taken from KFShotgunFire for lunging
    if (Instigator != none )
    {
        if( Instigator.Physics != PHYS_Falling && !Instigator.bIsCrouched )
        {
            NewMomentum = KickMomentum >> Instigator.GetViewRotation(); //  Calculate here instead of in the function
            // Prevent High Jumping and Faster Falling from aiming high or low
            if (NewMomentum.Z >= 25)
                NewMomentum.Z = 25;
            else if (NewMomentum.Z <= 0)
                NewMomentum.Z = 0;
            Instigator.AddVelocity(NewMomentum);
        }
    }
    //End addition

	// client
	if (Instigator.IsLocallyControlled())
	{
		ShakeView();
		PlayFiring();
		//FlashMuzzleFlash();
		//StartMuzzleSmoke();
		ClientPlayForceFeedback(FireForce);
	}
	else // server
		ServerPlayFiring();

	Weapon.IncrementFlashCount(ThisModeNum);

	// set the next firing time. must be careful here so client and server do not get out of sync
	if (bFireOnRelease)
	{
		if (bIsFiring)
			NextFireTime += MaxHoldTime + FireRate;
		else
			NextFireTime = Level.TimeSeconds + FireRate;
	}
	else
	{
		NextFireTime += FireRate;
		NextFireTime = FMax(NextFireTime, Level.TimeSeconds);
	}

	Load = AmmoPerFire;
	HoldTime = 0;

	if (Instigator.PendingWeapon != Weapon && Instigator.PendingWeapon != None)
	{
		bIsFiring = false;
		Weapon.PutDown();
	}
}

simulated function bool AllowFire()
{
    if(KFWeapon(Weapon).bIsReloading)
        return false;
    if(KFPawn(Instigator).SecondaryItem!=none)
        return false;
    if(KFPawn(Instigator).bThrowingNade)
        return false;
    if ( KFWeapon(Weapon).bAimingRifle )
        return false;

    return Super.AllowFire();
}

function Timer()
{
    //local KFMeleeGun MGun;
    local bool bHitActor;
    local Actor HitActor;
    local Pawn Victim;
    local KFMonster Zed;
    local vector StartTrace, EndTrace, HitLocation, HitNormal;
    local rotator PointRot;
    local int MyDamage;
    local bool bBackStabbed;
    local vector dir, lookdir;
    local float DiffAngle, VictimDistSq;

    /* MGun = KFMeleeGun(Weapon);
    if (MGun == none || mGun.bNoHit)
        return; */

    MyDamage = MeleeDamage;
    StartTrace = Instigator.Location + Instigator.EyePosition();

    if (Instigator.Controller != none && !Instigator.Controller.bIsPlayer && Instigator.Controller.Enemy != none) {
        PointRot = rotator(Instigator.Controller.Enemy.Location - StartTrace); // Give aimbot for bots.
    }
    else {
        PointRot = Instigator.GetViewRotation();
    }

    // Instigator.ClearStayingDebugLines();

    EndTrace = StartTrace + vector(PointRot) * WeaponRange;
    HitActor = Instigator.Trace(HitLocation, HitNormal, EndTrace, StartTrace, true);
    if (HitActor != None) {
        // Instigator.DrawStayingDebugLine(StartTrace, HitLocation, 0, 255, 0);
        bHitActor = true;
        ImpactShakeView();

        if (HitActor.IsA('ExtendedZCollision')) {
            HitActor = HitActor.Base;
        }

        Victim = Pawn(HitActor);
        Zed = KFMonster(HitActor);
        /* if (Victim != none && MGun.BloodyMaterial != none) {
            Weapon.Skins[MGun.BloodSkinSwitchArray] = MGun.BloodyMaterial;
            Weapon.texture = Weapon.default.Texture;
        } */
        if (Level.NetMode==NM_Client) {
            if (Victim != none) {
                Weapon.PlayOwnedSound(MeleeHitSounds[Rand(MeleeHitSounds.length)],SLOT_None,MeleeHitVolume,,,,false);
            }
        }
        else {
            if (Victim != none && !Victim.IsA('Vehicle')
                    && Normal(Victim.Location - Instigator.Location) dot vector(Victim.Rotation) > 0) {
                bBackStabbed = true;
                MyDamage*=2;
            }

            if (Zed != none) {
                Zed.bBackstabbed = bBackStabbed;
                Zed.TakeDamage(MyDamage, Instigator, HitLocation, vector(PointRot), hitDamageClass) ;
                if (MeleeHitSounds.Length > 0) {
                    Weapon.PlaySound(MeleeHitSounds[Rand(MeleeHitSounds.length)],SLOT_None,MeleeHitVolume,,,,false);
                }
                if (Zed.Mass <= Instigator.Mass && VSizeSquared(Instigator.Velocity) > 90000) {
                    Zed.FlipOver();
                }
            }
            else {
                HitActor.TakeDamage(MyDamage, Instigator, HitLocation, vector(PointRot), hitDamageClass) ;
                Spawn(HitEffectClass,,, HitLocation, rotator(HitLocation - StartTrace));
            }
        }
    }

    if (WideDamageMinHitAngle <= 0)
        return;

    lookdir = Normal(Vector(Instigator.GetViewRotation()));
    foreach Weapon.VisibleCollidingActors(class'Pawn', Victim, 2*weaponRange, StartTrace) {
        if (Victim == HitActor || Victim == Instigator || Victim.Health <= 0)
            continue;

        EndTrace = Victim.Location;
        if (bHitActor) {
            // align horizontal plane of all hits
            EndTrace.Z = HitLocation.Z;
            // Instigator.DrawStayingDebugLine(StartTrace, EndTrace, 0, 255, 255);
        }
        else {
            // a dirty hack
            EndTrace.Z += 0.7 * Victim.CollisionHeight;
            // Instigator.DrawStayingDebugLine(StartTrace, EndTrace, 255, 0, 0);
        }

        VictimDistSq = VSizeSquared(EndTrace - StartTrace);
        if (VictimDistSq > ((Victim.CollisionRadius + 1.1*weaponRange) ** 2))
            continue;

        dir = Normal(EndTrace - StartTrace);
        DiffAngle = lookdir dot dir;

        if (DiffAngle < WideDamageMinHitAngle)
            continue;

        Victim.TakeDamage(MyDamage*DiffAngle, Instigator, EndTrace - dir * Victim.CollisionRadius, dir,
                hitDamageClass);
        if(MeleeHitSounds.Length > 0) {
            if (Level.NetMode==NM_Client) {
                Victim.PlayOwnedSound(MeleeHitSounds[Rand(MeleeHitSounds.length)],SLOT_None,MeleeHitVolume,,,,false);
            }
            else {
                Victim.PlaySound(MeleeHitSounds[Rand(MeleeHitSounds.length)],SLOT_None,MeleeHitVolume,,,,false);
            }
        }
    }
}

defaultproperties
{
     MeleeDamage=100
     KickMomentum=(X=300.000000)
     WideDamageMinHitAngle=0.75
     ProxySize=0.150000
     weaponRange=120
     DamagedelayMin=0.35
     DamagedelayMax=0.65
     hitDamageClass=Class'DamTypeMosinB'
     MeleeHitSounds(0)=Sound'KF_AxeSnd.AxeImpactBase.Axe_HitFlesh4'
     bWaitForRelease=True
     FireAnim="bash"
     FireRate=1.0
     BotRefireRate=1.100000
}
