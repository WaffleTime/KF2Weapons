class PulverizerPickup extends KFWeaponPickup;

defaultproperties
{
    InventoryType=class'Pulverizer'
    ItemName="Pulverizer"
    ItemShortName="Pulverizer"
    Description="A sledgehammer combined with a makeshift shotgun."
    PickupMessage="You got the Pulverizer."
    Weight=6.000000
    cost=1300
    AmmoCost=85
    BuyClipSize=5
    AmmoItemName="Pulverizer shells"
    PowerValue=75
    SpeedValue=30
    RangeValue=-10
    CorrespondingPerkIndex=4
    EquipmentCategoryID=0
    StaticMesh=StaticMesh'KF2_Weapons.pickups.Pulverizer_Pickup'
    CollisionRadius=27.000000
    CollisionHeight=5.000000
    PickupSound=Sound'KF_AxeSnd.Axe_Pickup'
    PickupForce="AssaultRiflePickup"
}
