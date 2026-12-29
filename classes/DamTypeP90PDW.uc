class DamTypeP90PDW extends KFProjectileWeaponDamageType
	abstract;

defaultproperties
{
    HeadShotDamageMult=1.1 //Def KF1 value
    WeaponClass=Class'P90PDW'
    DeathString="%k killed %o (P90)."
    FemaleSuicide="%o shot herself in the foot."
    MaleSuicide="%o shot himself in the foot."
    KDamageImpulse=900
    KDeathUpKick=-300
    KDeathVel=100
}
