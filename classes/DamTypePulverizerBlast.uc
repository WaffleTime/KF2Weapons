// The explosion. A DamTypeFrag child for Demolitionist, flagged as melee for Berserker.
class DamTypePulverizerBlast extends DamTypeFrag
    abstract;

defaultproperties
{
    WeaponClass=class'Pulverizer'
    HeadShotDamageMult=1.0
    bCheckForHeadShots=true
    bIsMeleeDamage=true
    bIsExplosive=true
    bLocationalHit=true
    DeathString="%k blew %o apart with a Pulverizer."
}
