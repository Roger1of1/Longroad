# Character reference · Three ages, v4

Use [Three-Ages-v4.png](Three-Ages-v4.png) as the visual baseline for new Longroad character art and animation. It shows one person at three ages, all facing right in strict profile. The child's watercolor sets the brushwork. The sheet sets the proportions and clothing for each age.

![A child in a yellow sweater, an adult in a belted yellow coat and an older man with a cane, facing right on the same baseline](Three-Ages-v4.png)

## Drawing from the sheet

The original PNG is 2432 × 2304 pixels on white. The three optional crop boxes below use source pixels, measured from the upper left. All three preserve the same scale, top margin of the sheet and ground line. Keep the soles at about y = 2198 in this coordinate system. The older man's cane tip meets that line too.

| Clip age | Standing height | Crop (x, y, width, height) | Details to preserve |
| --- | ---: | --- | --- |
| `child` | 86% | `0, 0, 800, 2304` | Rounded brown hair, rosy cheek, roomy yellow sweater, long scarf tail. |
| `middle` | 100% | `736, 0, 800, 2304` | Original adult profile, slim build, long coat, folded collar, belt and cuff strap with button. |
| `old` | 96% | `1560, 0, 800, 2304` | Smaller head as drawn, warm white hair, small round glasses, plain yellow vest, cream sleeves and wooden cane. |

Scale all three with the same factor. Cropping each figure tightly and fitting it to the same height would lose the age differences. Keep the brick-red scarf, warm yellow, chocolate trousers, dark shoes, thin brown contour and watercolor edges consistent. Check the head scale against each figure's own shoulders.

## Animation handoff

The [coastal prototype](../../../examples/coastal-walk/) sets the direction for scenery and camera movement. Its character frames and the [existing Home clips](../../../App/DrawnHome/) predate this reference. The prototype still plays those earlier drawings.

Compare each existing pose with the sheet before reusing its artwork. Timing, contact points and [move definitions](../../../tools/drawn-moves/) can still inform a redraw. For seated and moving poses, carry over the face and garment proportions. Match the entry and exit of each gesture to the same rest drawing, and check foot and cane contact during playback. Review at actual App and Widget sizes before replacing the current packs.

This reference lives outside the app and widget targets. This change leaves the existing clips, fonts and animation code in place.
