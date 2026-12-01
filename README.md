# Bag Queue

![Bag Queue](BagQueue/publish/screenshot.png)

Bag Queue is a small quality-of-life addon that takes the bag chores out of town visits. Mark items while you quest,
and the next bank, vendor or mailbox handles them for you. Buttons beside Clean Up Bags each mark items for one
trip:

| Button | Marked items | When |
|---|---|---|
| Bank (vault) | Move into the bank | The next time you open a bank |
| Sell (coins) | Sell to the vendor | The next time you open a vendor |
| Mail (letter) | Attach to a new mail | The next time you open the Send Mail tab |

## How to use it

1. Open your bags and click one of the buttons. Its border and underline light up, ineligible items dim, and markable items take clicks to mark.
2. Click items to mark them. Marked items show a circular badge in their top-right corner and a Bag Queue line in their tooltip. Click an item again to unmark it.
3. Click the button again, or close your bags, to stop marking.

Hover any button to see the items currently marked for it (with an estimated vendor total on Sell) and how many stacks are queued. **Shift-right-click** a button to clear all marks of that kind.

Marks follow the item, not the slot, so a marked stack stays marked when you move it or loot more of it. They are saved
per character.

At the bank, marked items go into whichever bank tab the bank window shows. At a vendor, they sell on the goods tab,
the same as a right-click, and chat says how much gold they brought in. At a mailbox, up to 12 marked stacks attach to
the mail; type a name and press Send, and the next batch attaches. Closing the mailbox unsent keeps the marks.

## What it won't mark

- To sell: items with no sell price, and items you can still refund. Sell refundable items yourself so you choose
  between a refund and a sale.
- For mail: soulbound items, and items you can still refund.

Chat says why when it refuses an item.

## Separate bags

With combined bags, the buttons sit in the top row beside Clean Up Bags. With separate bags, the backpack's top row is
too narrow, so they stand in a column just outside its left edge.

## Requirements

- World of Warcraft Forever

Extract the zip into `Interface\AddOns` so you get an `Interface\AddOns\BagQueue` folder, then type `/reload` in game.

## Source and feedback

The code is on GitHub under the MIT licence: [github.com/ctjerm/bag-queue](https://github.com/ctjerm/bag-queue).
Report bugs and ideas there.

If Bag Queue saves you time, you can [buy me a coffee](https://buymeacoffee.com/ctjerm).
