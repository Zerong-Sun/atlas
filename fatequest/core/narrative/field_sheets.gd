extends RefCounted

## Reading order of the painted sheets, two neighbouring cells per journey.
## The four early investigations have separate foreground props.
const PAIRS := [
	"coast2","coast3","coast4","coast5","coast6","coast7","coast10","coast11",
	"coast12","east1","east2","east3","east4","east6","south1","south2",
	"south3","south4","south5","west1","west2","west3","west4","west5",
	"west6","inner1","inner2","inner3","inner4","inner5","inner6","inner7",
]

## In atlas order after the journey pairs. The UI uses this order to select the crop.
const LOCAL := {
	"ev-thread-caiju-return":"compare.caiju.bag",
	"ev-road-13":"compare.road.tide",
	"ev-balc-mentor":"compare.balc.map",
	"ev-caiju-entry":"compare.caiju.bank",
}
