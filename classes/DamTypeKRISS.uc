class DamTypeKRISS extends KFProjectileWeaponDamageType
	abstract;

defaultproperties
{
    HeadShotDamageMult=1.1 //Def KF1 value
    WeaponClass=Class'KRISS'
    DeathString="%k killed %o (Kriss)."
    FemaleSuicide="%o shot herself in the foot."
    MaleSuicide="%o shot himself in the foot."
    KDamageImpulse=900
    KDeathUpKick=-300
    KDeathVel=100
}
