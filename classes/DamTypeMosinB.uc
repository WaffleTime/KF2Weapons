class DamTypeMosinB extends DamTypeKFSnipe
	abstract;

defaultproperties
{
    HeadShotDamageMult=2.0
    WeaponClass=Class'MosinNagant'
    DeathString="%k killed %o (Mosin)."
    FemaleSuicide="%o stabbed herself in the foot."
    MaleSuicide="%o stabbed himself in the foot."
    // Copied fomr DamTypeMelee
	PawnDamageEmitter=class'ROEffects.ROBloodPuff'
	LowDetailEmitter=ROEffects.ROBloodPuffSmall
	LowGoreDamageEmitter=ROEffects.ROBloodPuffNoGore
    bIsMeleeDamage=True
    bLocationalHit=true
    KDeathUpKick=25
}
