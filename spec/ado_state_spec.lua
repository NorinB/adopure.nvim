local assert = require("luassert.assert")

describe("ado state", function()
    local real = { api = package.loaded["adopure.api"], notify = vim.notify }
    local full_description = string.rep("A long description. ", 40)
    local notifications, pull_request_result

    ---@return adopure.PullRequest
    local function listed_pull_request()
        return { ---@diagnostic disable-line: missing-fields
            pullRequestId = 42,
            title = "Listed title",
            description = full_description:sub(1, 400),
            url = "https://example.invalid/pullRequests/42",
        }
    end

    before_each(function()
        notifications = {}
        pull_request_result = { { pullRequestId = 42, title = "Listed title", description = full_description }, nil }
        vim.notify = function(message) ---@diagnostic disable-line: duplicate-set-field
            table.insert(notifications, message)
        end
        package.loaded["adopure.api"] = {
            get_connection_data = function()
                return { authorizedUser = { id = "me" } }, nil
            end,
            get_pull_request = function()
                return unpack(pull_request_result, 1, 2)
            end,
            get_pull_request_iterations = function()
                return { { id = 1 } }, nil
            end,
            get_pull_request_threads = function()
                return {}, nil
            end,
        }
    end)

    after_each(function()
        package.loaded["adopure.api"] = real.api
        vim.notify = real.notify
    end)

    it("loads the complete description, which the pull request list truncates", function()
        local pull_request = listed_pull_request()
        local state = require("adopure.types.ado_state").AdoState:new({ name = "repo" }, pull_request, ".")
        assert.are.equal(pull_request, state.active_pull_request)
        assert.are.same(full_description, state.active_pull_request.description)
        assert.are.same({}, notifications)
    end)

    it("keeps the listed pull request and warns when the complete one cannot be fetched", function()
        pull_request_result = { nil, "Failed to retrieve pull request; boom" }
        local state = require("adopure.types.ado_state").AdoState:new({ name = "repo" }, listed_pull_request(), ".")
        assert.are.same(400, #state.active_pull_request.description)
        assert.are.same(1, #notifications)
        assert.is_truthy(notifications[1]:find("description may be incomplete", 1, true))
        assert.are.same(1, state.active_pull_request_iteration.id)
    end)
end)
