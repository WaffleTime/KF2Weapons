// Never spawned. Holds the blast stats so that a trader panel can read them
// from PulverizerFireB.ProjectileClass without depending on this package.
class PulverizerBlastInfo extends Projectile;

defaultproperties
{
    Damage=950.000000
    DamageRadius=420.000000
    MyDamageType=class'DamTypePulverizerBlast'
}
