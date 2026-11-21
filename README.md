# Bag Queue

Bag Queue is a small quality-of-life addon that takes the bag chores out of town visits. Mark items while you quest,
and the next bank, vendor or mailbox handles them for you. Three buttons beside Clean Up Bags each mark items for one
trip:

| Button | Marked items | When |
|---|---|---|
| Bank (vault) | Move into the bank | The next time you open a bank |
| Sell (coins) | Sell to the vendor | The next time you open a vendor |
| Mail (letter) | Attach to a new mail | The next time you open the Send Mail tab |

## How to use it

1. Open your bags and click one of the three buttons. It lights up, and your bag items get a cover you can click.
2. Click items to mark them. A marked item shows the button's icon in its corner. Click it again to unmark it.
3. Click the button again, or close your bags, to stop marking.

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

Extract the zip into `Interface\AddOns` so you get an `Interface\AddOns\BagQueue` folder, then restart the game.

## Source and feedback

The code is on GitHub under the MIT licence: [github.com/ctjerm/bag-queue](https://github.com/ctjerm/bag-queue).
Report bugs and ideas there.

If Bag Queue saves you time, you can [buy me a coffee](https://buymeacoffee.com/ctjerm).
