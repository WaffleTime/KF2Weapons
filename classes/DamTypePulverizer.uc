// Both swings: melee damage, so Berserker bonuses apply
class DamTypePulverizer extends DamTypeMelee
    abstract;

defaultproperties
{
    WeaponClass=class'Pulverizer'
    DeathString="%k pulverized %o."
    KDamageImpulse=3000.000000
    KDeathVel=175.000000
}
