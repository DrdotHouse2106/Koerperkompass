package main

// Module beschreibt ein Modul – dasselbe Schema wie in der App (app/Koerperkompass/Modules).
// Neues Modul: Datei module_<id>.go anlegen und in der Liste unten eintragen.
type Module struct {
	ID     string  `json:"id"`
	Name   string  `json:"name"`
	Symbol string  `json:"symbol"` // SF-Symbol in der App
	Fields []Field `json:"fields"`
}

// Field ist ein Zahlenfeld eines Moduls. Agg legt fest, wie es zusammengefasst wird:
// "sum"  = pro Tag addieren, dann Tagesdurchschnitt (z. B. Kalorien),
// "avg"  = Durchschnitt aller Werte (z. B. Ruhepuls),
// "last" = Verlauf erster → letzter Wert (z. B. Gewicht).
type Field struct {
	Key  string `json:"key"`
	Name string `json:"name"`
	Unit string `json:"unit"`
	Agg  string `json:"agg"`
}

// modules: die Liste aller Module. Reihenfolge = Reihenfolge in der Analyse.
var modules = []Module{quests, nutrition, body, activity, water, training, exercises, recipes, mood, sleep, symptoms}

func moduleByID(id string) *Module {
	for i := range modules {
		if modules[i].ID == id {
			return &modules[i]
		}
	}
	return nil
}
