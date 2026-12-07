		grip.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				resizing, startMouse, startSize = true, input.Position, root.Size
			end
		end)
		window:_Connect(UserInputService.InputChanged, function(input)
			if
				resizing
				and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
			then
				local d = (input.Position - startMouse) / window._scale.Scale
				root.Size = UDim2.fromOffset(
					math.clamp(startSize.X.Offset + d.X, 620, 1400),
					math.clamp(startSize.Y.Offset + d.Y, 400, 900)
				)
			end
		end)
		window:_Connect(UserInputService.InputEnded, function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				if resizing then
					resizing = false
					window:_Fit()
				end
			end
		end)
	end

	-- Dragging ----------------------------------------------------------------
	local dragging, dragStart, startPos = false, nil, nil
	local function dragHandle(handle)
		handle.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging, dragStart, startPos = true, input.Position, root.Position
			end
		end)
	end
	dragHandle(sideHead)
	dragHandle(topbar)
	window:_Connect(UserInputService.InputChanged, function(input)
		if
			dragging
			and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
		then
			local d = input.Position - dragStart
			root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	window:_Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	-- Toggle key / mobile button / scale ------------------------------------------
	window:_Connect(UserInputService.InputBegan, function(input, gpe)
		if not gpe and window.ToggleKey and input.KeyCode == window.ToggleKey then
			window:Toggle()
		end
	end)
	if cfg.MobileButton == true or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then
		local mb = Create("TextButton", {
			Text = "",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Size = UDim2.fromOffset(44, 44),
			BorderSizePixel = 0,
			Parent = gui,
		})
		Bind(mb, { BackgroundColor3 = "Card" })
		Corner(mb, 22)
		Glass(mb, 0.18)
		GlassStroke(mb, "Accent", 0.18, 1.5)
		Icon(mb, cfg.Icon or "zap", 20, "Accent", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		mb.MouseButton1Click:Connect(function()
			window:Toggle()
		end)
		window._mobile = mb
	end
	if workspace.CurrentCamera then
		window:_Connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function()
			window:_Fit()
		end)
	end
	window:_Fit()

	return window
end

function Lumen:Unload()
	for i = #self.Windows, 1, -1 do
		self.Windows[i]:Destroy()
	end
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
	table.clear(self.Options)
	table.clear(self.Flags)
	table.clear(Binds)
end

return Lumen
