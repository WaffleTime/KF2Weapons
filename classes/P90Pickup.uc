class P90Pickup extends KFWeaponPickup;

defaultproperties
{
     cost=1100
     BuyClipSize=50
     AmmoCost=25 //36
     ItemName="P90"
     ItemShortName="P90"
     Description="A compact bullpup SMG with a 50 round magazine."
     PickupMessage="You got the P90"
     StaticMesh=StaticMesh'KF2_Weapons.pickups.P90_Pickup'
     InventoryType=class'P90PDW'
     Weight=5
     EquipmentCategoryID=2
     CorrespondingPerkIndex=2
     PickupSound=Sound'KF_RifleSnd.Rifle_Pickup'
     DrawScale=1.000000
     CollisionRadius=25.000000
     CollisionHeight=5.000000
     PowerValue=40
     SpeedValue=85
     RangeValue=65
}
