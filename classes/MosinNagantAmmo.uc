class MosinNagantAmmo extends KFAmmunition;

#EXEC OBJ LOAD FILE=InterfaceContent.utx

defaultproperties
{
     MaxAmmo=65
     InitialAmount=25
     AmmoPickupAmount=5
     PickupClass=Class'MosinNagantAmmoPickup'
     IconMaterial=Texture'KillingFloorHUD.Generic.HUD'
     IconCoords=(X1=338,Y1=40,X2=393,Y2=79)
     ItemName="Rifle bullets"
}
