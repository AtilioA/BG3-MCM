--[[
    This file has code adapted from BG3ModManager sources originally licensed under the MIT License. The terms of the MIT License are as follows:

    MIT License

    Copyright (c) 2019 LaughingLeader

    Permission is hereby granted, free of charge, to any person obtaining a copy
    of this software and associated documentation files (the "Software"), to deal
    in the Software without restriction, including without limitation the rights
    to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
    copies of the Software, and to permit persons to whom the Software is
    furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in all
    copies or substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
    IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
    FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
    AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
    LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
    OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
    SOFTWARE.
--]]

IgnoredModDependencies = {
    IgnoreBuiltinPath = {
        "Game/GUI/Assets",
    },
    Mods = {
        ["991c9c7a-fb80-40cb-8f0d-b92d4e80e9b1"] = {
            Name = "Gustav",
            UUID = "991c9c7a-fb80-40cb-8f0d-b92d4e80e9b1",
            Author = "Larian Studios",
            Description = "The main story campaign dependency.",
            Reason = "Vanilla pak file",
        },
        ["e842840a-2449-588c-b0c4-22122cfce31b"] = {
            Name = "DiceSet_01",
            UUID = "e842840a-2449-588c-b0c4-22122cfce31b",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        ["28ac9ce2-2aba-8cda-b3b5-6e922f71b6b8"] = {
            Name = "GustavDev",
            UUID = "28ac9ce2-2aba-8cda-b3b5-6e922f71b6b8",
            Author = "Larian Studios",
            Description = "The main story campaign.",
            Tags = "Campaign",
            Reason = "Vanilla pak file",
        },
        ["b176a0ac-d79f-ed9d-5a87-5c2c80874e10"] = {
            Name = "DiceSet_02",
            UUID = "b176a0ac-d79f-ed9d-5a87-5c2c80874e10",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        ["e0a4d990-7b9b-8fa9-d7c6-04017c6cf5b1"] = {
            Name = "DiceSet_03",
            UUID = "e0a4d990-7b9b-8fa9-d7c6-04017c6cf5b1",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        ["77a2155f-4b35-4f0c-e7ff-4338f91426a4"] = {
            Name = "DiceSet_04",
            UUID = "77a2155f-4b35-4f0c-e7ff-4338f91426a4",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        ["ed539163-bb70-431b-96a7-f5b2eda5376b"] = {
            Name = "Shared",
            UUID = "ed539163-bb70-431b-96a7-f5b2eda5376b",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        ["3d0c5ff8-c95d-c907-ff3e-34b204f1c630"] = {
            Name = "SharedDev",
            UUID = "3d0c5ff8-c95d-c907-ff3e-34b204f1c630",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        ["e5c9077e-1fca-4f24-b55d-464f512c98a8"] = {
            Name = "FW3",
            UUID = "e5c9077e-1fca-4f24-b55d-464f512c98a8",
            Author = "Larian Studios",
            Description = "Shared project",
            Reason = "Vanilla pak file",
        },
        ["9dff4c3b-fda7-43de-a763-ce1383039999"] = {
            Name = "Engine",
            UUID = "9dff4c3b-fda7-43de-a763-ce1383039999",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        ["ee4989eb-aab8-968f-8674-812ea2f4bfd7"] = {
            Name = "DiceSet_06",
            UUID = "ee4989eb-aab8-968f-8674-812ea2f4bfd7",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        ["b77b6210-ac50-4cb1-a3d5-5702fb9c744c"] = {
            Name = "Honour",
            UUID = "b77b6210-ac50-4cb1-a3d5-5702fb9c744c",
            Author = "Larian Studios",
            Description = "Honour difficulty mode.",
            Reason = "Vanilla pak file",
        },
        ["ee5a55ff-eb38-0b27-c5b0-f358dc306d34"] = {
            Name = "ModBrowser",
            UUID = "ee5a55ff-eb38-0b27-c5b0-f358dc306d34",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        ["630daa32-70f8-3da5-41b9-154fe8410236"] = {
            Name = "MainUI",
            UUID = "630daa32-70f8-3da5-41b9-154fe8410236",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        ["cb555efe-2d9e-131f-8195-a89329d218ea"] = {
            Name = "GustavX",
            UUID = "cb555efe-2d9e-131f-8195-a89329d218ea",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        ["767d0062-d82c-279c-e16b-dfee7fe94cdd"] = {
            Name = "HonourX",
            UUID = "767d0062-d82c-279c-e16b-dfee7fe94cdd",
            Author = "Larian Studios",
            Description = "",
            Reason = "Vanilla pak file",
        },
        -- ["4cb0fd40-7212-4fe9-8733-9a8dbc6637ae"] = {
        --     Name = "unique_tav",
        --     UUID = "4cb0fd40-7212-4fe9-8733-9a8dbc6637ae",
        --     Author = "kartoffel Trips KittHaven",
        --     Description = "Unique Tav",
        --     Reason = "SE bug: mod has no PublishVersion and SE returns 0.0.0.0 as version"
        -- }
    },
}
