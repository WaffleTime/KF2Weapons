// Light swing: never uses a shell
class PulverizerFire extends PulverizerMeleeFire;

defaultproperties
{
    AmmoClass=class'PulverizerAmmo'
    AmmoPerFire=0
    HitGrace=0.15
    MeleeDamage=185
    weaponRange=90.000000
    WideDamageMinHitAngle=0.65
    FireRate=0.75
    OpenerInterval=0.95
    FireAnim="Atk_F"
    DamagedelayMin=0.40
    DamagedelayMax=0.70
    hitDamageClass=class'DamTypePulverizer'
    MeleeHitSoundRefs(0)="KF_AxeSnd.Axe_HitFlesh"
    MeleeHitSounds(0)=Sound'KF_AxeSnd.Axe_HitFlesh'
    HitEffectClass=class'AxeHitEffect'
}
