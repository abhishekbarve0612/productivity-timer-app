"use client"

import { useState } from "react"
import { Check, Plus, Trash2, X } from "lucide-react"
import {
  Sheet,
  SheetContent,
  SheetDescription,
  SheetHeader,
  SheetTitle,
} from "@/components/ui/sheet"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { ScrollArea } from "@/components/ui/scroll-area"
import { cn } from "@/lib/utils"
import type { ChecklistItem } from "@/lib/tempo/types"

export function ChecklistPanel({
  open,
  onOpenChange,
  items,
  onAdd,
  onToggle,
  onDelete,
  onClear,
}: {
  open: boolean
  onOpenChange: (open: boolean) => void
  items: ChecklistItem[]
  onAdd: (text: string) => void
  onToggle: (id: string) => void
  onDelete: (id: string) => void
  onClear: () => void
}) {
  const [draft, setDraft] = useState("")
  const completed = items.filter((i) => i.done).length

  const submit = () => {
    const text = draft.trim()
    if (!text) return
    onAdd(text)
    setDraft("")
  }

  return (
    <Sheet open={open} onOpenChange={onOpenChange}>
      <SheetContent side="right" className="w-full gap-0 sm:max-w-sm">
        <SheetHeader className="border-b">
          <SheetTitle>Session Tasks</SheetTitle>
          <SheetDescription>
            {items.length === 0
              ? "Add what you want to get through."
              : `${completed} of ${items.length} done this session`}
          </SheetDescription>
        </SheetHeader>

        <div className="flex items-center gap-2 p-4">
          <Input
            value={draft}
            onChange={(e) => setDraft(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === "Enter") submit()
            }}
            placeholder="Add a task or question"
            aria-label="New task"
          />
          <Button size="icon" onClick={submit} aria-label="Add task">
            <Plus />
          </Button>
        </div>

        <ScrollArea className="flex-1">
          <ul className="flex flex-col gap-1 px-4 pb-4">
            {items.map((item) => (
              <li
                key={item.id}
                className="group flex items-center gap-3 rounded-lg px-2 py-2 hover:bg-muted/60"
              >
                <button
                  onClick={() => onToggle(item.id)}
                  aria-label={item.done ? "Mark incomplete" : "Mark complete"}
                  className={cn(
                    "flex size-5 shrink-0 items-center justify-center rounded-md border transition-colors",
                    item.done
                      ? "border-primary bg-primary text-primary-foreground"
                      : "border-border text-transparent hover:border-foreground/40",
                  )}
                >
                  <Check className="size-3.5" />
                </button>
                <span
                  className={cn(
                    "flex-1 text-sm",
                    item.done && "text-muted-foreground line-through",
                  )}
                >
                  {item.text}
                </span>
                <button
                  onClick={() => onDelete(item.id)}
                  aria-label="Delete task"
                  className="text-muted-foreground/0 transition-colors group-hover:text-muted-foreground hover:!text-destructive"
                >
                  <Trash2 className="size-4" />
                </button>
              </li>
            ))}
            {items.length === 0 && (
              <li className="px-2 py-8 text-center text-sm text-muted-foreground">
                No tasks yet.
              </li>
            )}
          </ul>
        </ScrollArea>

        {items.length > 0 && (
          <div className="border-t p-4">
            <Button
              variant="ghost"
              size="sm"
              onClick={onClear}
              className="text-muted-foreground"
            >
              <X data-icon="inline-start" />
              Clear list
            </Button>
          </div>
        )}
      </SheetContent>
    </Sheet>
  )
}
